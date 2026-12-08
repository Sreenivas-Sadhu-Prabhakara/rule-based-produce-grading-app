import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:produce_grader/domain/grader.dart';
import 'package:produce_grader/domain/lot.dart';
import 'package:produce_grader/domain/templates.dart';

final standard = exampleIndiaFresh('s1');
const shell = Lot(
  id: 'L-001',
  farmer: 'Ramesh',
  collectionPoint: 'Lasalgaon',
  netGrams: 500000,
  assessments: [],
);
final at = DateTime.utc(2026, 12, 8, 9, 30);

Sample clean() =>
    Sample(sizesMm: List.filled(20, 55), sampleUnits: 20, defectiveUnits: 0);

Assessment first() => assess(
  lot: shell,
  standard: standard,
  sample: clean(),
  grader: ' Asha ',
  at: at,
  photoSha256: sha256Hex(utf8.encode('photo bytes')),
);

void main() {
  test('sha256Hex matches a known vector', () {
    expect(
      sha256Hex(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('canonical JSON ignores key order', () {
    expect(
      canonicalJson({
        'b': 1,
        'a': {
          'd': 2,
          'c': [
            3,
            {'f': 4, 'e': 5},
          ],
        },
      }),
      '{"a":{"c":[3,{"e":5,"f":4}],"d":2},"b":1}',
    );
  });

  test('an assessment is graded, priced and sealed', () {
    final a = first();
    expect(a.grader, 'Asha');
    expect(a.result.gradeName, 'Grade I');
    expect(a.price!.lotMinMinor, 1200000); // 500 kg × ₹24
    expect(a.recordSha256, hasLength(64));
    expect(verifyAssessment(shell, a), isTrue);
    expect(regradeMatches(a), isTrue);
  });

  test('sealing is deterministic', () {
    expect(first().recordSha256, first().recordSha256);
  });

  test('the seal survives storage and reload', () {
    final lot = shell.withAssessment(first());
    final back = Lot.fromJson(
      jsonDecode(jsonEncode(lot.toJson())) as Map<String, Object?>,
    );
    expect(verifyAssessment(back, back.current), isTrue);
    expect(back.current.recordSha256, lot.current.recordSha256);
  });

  test('editing the stored record breaks the seal', () {
    final lot = shell.withAssessment(first());
    final json = jsonDecode(jsonEncode(lot.toJson())) as Map<String, Object?>;

    // Someone bumps the lot weight after grading.
    final heavier = Map<String, Object?>.of(json)..['netGrams'] = 600000;
    final l1 = Lot.fromJson(heavier);
    expect(verifyAssessment(l1, l1.current), isFalse);

    // Someone softens a defect count.
    final a = (json['assessments']! as List).first as Map<String, Object?>;
    final sample = Map<String, Object?>.of(a['sample']! as Map<String, Object?>)
      ..['defectiveUnits'] = 1;
    final edited = Map<String, Object?>.of(json)
      ..['assessments'] = [Map<String, Object?>.of(a)..['sample'] = sample];
    final l2 = Lot.fromJson(edited);
    expect(verifyAssessment(l2, l2.current), isFalse);
  });

  test('a grade typed over its own measurements is caught', () {
    final a = assess(
      lot: shell,
      standard: standard,
      sample: Sample(
        sizesMm: [...List.filled(10, 55), ...List.filled(10, 20)],
        sampleUnits: 20,
        defectiveUnits: 0,
      ),
      grader: 'Asha',
      at: at,
    );
    expect(a.result.outcome, Outcome.belowGrade);
    // Forge "Grade I" and re-seal: the hash now matches, the grade does not.
    final forged = Assessment.fromJson({
      ...a.toJson(),
      'result': {...a.result.toJson(), 'outcome': 'graded', 'gradeIndex': 0},
    });
    expect(regradeMatches(forged), isFalse);
  });

  test('a re-grade adds to the history and never replaces it', () {
    final lot = shell.withAssessment(first());
    final again = lot.withAssessment(
      assess(
        lot: lot,
        standard: standard,
        sample: Sample(
          sizesMm: List.filled(20, 45),
          sampleUnits: 20,
          defectiveUnits: 0,
        ),
        grader: 'Ravi',
        at: at.add(const Duration(hours: 2)),
        reason: 'Farmer disputes',
      ),
    );
    expect(again.assessments, hasLength(2));
    expect(again.disputed, isTrue);
    expect(again.assessments.first.result.gradeName, 'Grade I');
    expect(again.current.result.gradeName, 'Grade II');
    expect(again.current.reason, 'Farmer disputes');
    for (final a in again.assessments) {
      expect(verifyAssessment(again, a), isTrue);
    }
  });

  test('the assessment keeps its own copy of the rules', () {
    final a = first();
    final looser = standard.copyWith(
      revision: 2,
      grades: [standard.grades.first.copyWith(minSizeMm: () => 10)],
    );
    expect(looser.grades.first.minSizeMm, 10);
    expect(a.standard.grades.first.minSizeMm, 50);
    expect(a.standard.revision, 1);
  });
}
