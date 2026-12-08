import 'package:flutter_test/flutter_test.dart';
import 'package:produce_grader/domain/grader.dart';
import 'package:produce_grader/domain/lot.dart';
import 'package:produce_grader/domain/register.dart';
import 'package:produce_grader/domain/templates.dart';

final standard = exampleIndiaFresh('s1');
final at = DateTime.utc(2026, 12, 8);

Lot lot(String id, int sizeMm, {int? regradeSizeMm}) {
  final shell = Lot(
    id: id,
    farmer: 'F',
    collectionPoint: 'P',
    netGrams: 1000,
    assessments: const [],
  );
  Assessment a(Lot l, int mm, [String reason = '']) => assess(
    lot: l,
    standard: standard,
    sample: Sample(
      sizesMm: List.filled(20, mm),
      sampleUnits: 20,
      defectiveUnits: 0,
    ),
    grader: 'G',
    at: at,
    reason: reason,
  );
  var l = shell.withAssessment(a(shell, sizeMm));
  if (regradeSizeMm != null) {
    l = l.withAssessment(a(l, regradeSizeMm, 'dispute'));
  }
  return l;
}

void main() {
  test('editing a standard bumps its revision', () {
    var r = Register.empty.withStandard(standard);
    expect(r.standardById('s1')!.revision, 1);
    r = r.withStandard(standard.copyWith(commodity: 'Onion'));
    expect(r.standards, hasLength(1));
    expect(r.standardById('s1')!.revision, 2);
    expect(r.standardById('s1')!.commodity, 'Onion');
    expect(r.withoutStandard('s1').standards, isEmpty);
  });

  test('lot ids are unique, ignoring case and spaces', () {
    final r = Register.empty.withLot(lot('L-1', 55));
    expect(r.lotIdTaken(' l-1 '), isTrue);
    expect(r.lotIdTaken('L-2'), isFalse);
  });

  test('newest lot first; replacing keeps one copy', () {
    var r = Register.empty.withLot(lot('A', 55)).withLot(lot('B', 55));
    expect(r.lots.map((l) => l.id), ['B', 'A']);
    r = r.withLot(lot('A', 45));
    expect(r.lots.map((l) => l.id), ['A', 'B']);
    expect(r.withoutLot('A').lots.map((l) => l.id), ['B']);
  });

  test('summary counts grades, rejects and changed re-grades', () {
    final r = Register.empty
        .withLot(lot('A', 55))
        .withLot(lot('B', 45))
        .withLot(lot('C', 20))
        .withLot(lot('D', 45, regradeSizeMm: 55))
        .withLot(lot('E', 55, regradeSizeMm: 55));
    final s = r.summary();
    expect(s.lots, 5);
    expect(s.byGrade, {'Grade I': 3, 'Grade II': 1});
    expect(s.belowGrade, 1);
    expect(s.regraded, 2);
    expect(s.changedOnRegrade, 1);
  });

  test('survives a JSON round trip, and rejects garbage', () {
    final r = Register.empty.withStandard(standard).withLot(lot('A', 55));
    final back = Register.fromJson(r.toJson());
    expect(back.toJson(), r.toJson());
    expect(
      verifyAssessment(back.lots.single, back.lots.single.current),
      isTrue,
    );
    expect(() => Register.fromJson('nope'), throwsFormatException);
  });
}
