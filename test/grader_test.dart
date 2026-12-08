import 'package:flutter_test/flutter_test.dart';
import 'package:produce_grader/domain/grader.dart';
import 'package:produce_grader/domain/standard.dart';

/// Three size+defect grades, like a fresh-produce standard.
const sizeStd = GradeStandard(
  id: 's',
  commodity: 'Onion',
  source: 'test',
  currency: Currency.inr,
  minSampleUnits: 10,
  grades: [
    GradeRule(
      name: 'Grade I',
      minSizeMm: 50,
      maxUndersizePermille: 100, // 10%
      maxDefectPermille: 50, // 5%
      priceMinMinor: 2400,
      priceMaxMinor: 2800,
    ),
    GradeRule(
      name: 'Grade II',
      minSizeMm: 40,
      maxUndersizePermille: 100,
      maxDefectPermille: 100,
      priceMinMinor: 1800,
      priceMaxMinor: 2300,
    ),
  ],
);

/// Moisture+defect grades, like a dry-grain standard.
const dryStd = GradeStandard(
  id: 'd',
  commodity: 'Corn',
  source: 'test',
  currency: Currency.php,
  grades: [
    GradeRule(
      name: 'Class I',
      maxMoistureTenths: 140,
      maxDefectPermille: 20,
      priceMinMinor: 1900,
      priceMaxMinor: 2100,
    ),
    GradeRule(
      name: 'Class II',
      maxMoistureTenths: 150,
      maxDefectPermille: 50,
      priceMinMinor: 1450,
      priceMaxMinor: 1690,
    ),
  ],
);

List<int> sizes(int big, int small, {int bigMm = 55, int smallMm = 45}) => [
  for (var i = 0; i < big; i++) bigMm,
  for (var i = 0; i < small; i++) smallMm,
];

void main() {
  group('size and defects', () {
    test('a clean sample gets the top grade', () {
      final r = gradeSample(
        sizeStd,
        Sample(sizesMm: sizes(20, 0), sampleUnits: 20, defectiveUnits: 0),
      );
      expect(r.outcome, Outcome.graded);
      expect(r.gradeName, 'Grade I');
      expect(r.trials, hasLength(1));
      expect(r.trials.single.checks.every((c) => c.passed), isTrue);
    });

    test('exactly on the limit passes ("not more than")', () {
      // 2 of 20 undersize = 10.0%, 1 of 20 defective = 5.0%: both at limit.
      final r = gradeSample(
        sizeStd,
        Sample(sizesMm: sizes(18, 2), sampleUnits: 20, defectiveUnits: 1),
      );
      expect(r.gradeName, 'Grade I');
    });

    test('one unit over the limit drops a grade, and says why', () {
      // 3 of 20 undersize = 15%: fails Grade I size, passes Grade II.
      final r = gradeSample(
        sizeStd,
        Sample(sizesMm: sizes(17, 3), sampleUnits: 20, defectiveUnits: 1),
      );
      expect(r.gradeName, 'Grade II');
      expect(r.gradeIndex, 1);
      final first = r.trials.first;
      expect(first.passed, isFalse);
      final size = first.checks.firstWhere((c) => c.measure == Measure.size);
      expect(size.passed, isFalse);
      expect(size.observed, '15.0% undersize (3 of 20), smallest 45 mm');
      expect(size.required, 'size ≥ 50 mm, at most 10.0% undersize');
    });

    test('defects alone can drop a grade', () {
      // 2 of 20 = 10% defective: fails I (5%), exactly meets II (10%).
      final r = gradeSample(
        sizeStd,
        Sample(sizesMm: sizes(20, 0), sampleUnits: 20, defectiveUnits: 2),
      );
      expect(r.gradeName, 'Grade II');
      expect(r.trials.first.checks.last.observed, '10.0% defective (2 of 20)');
    });

    test('failing every grade is below grade, with all trials shown', () {
      final r = gradeSample(
        sizeStd,
        Sample(
          sizesMm: sizes(10, 10, smallMm: 30),
          sampleUnits: 20,
          defectiveUnits: 0,
        ),
      );
      expect(r.outcome, Outcome.belowGrade);
      expect(r.gradeIndex, isNull);
      expect(r.label, 'Below grade');
      expect(r.trials, hasLength(2));
    });

    test('a unit exactly at the minimum size is not undersize', () {
      final r = gradeSample(
        sizeStd,
        Sample(
          sizesMm: List.filled(10, 50),
          sampleUnits: 10,
          defectiveUnits: 0,
        ),
      );
      expect(r.gradeName, 'Grade I');
    });
  });

  group('incomplete samples are never graded', () {
    test('missing sizes when the standard sizes', () {
      final r = gradeSample(
        sizeStd,
        const Sample(sampleUnits: 20, defectiveUnits: 0),
      );
      expect(r.outcome, Outcome.incomplete);
      expect(r.missing, contains('unit sizes'));
      expect(r.label, 'Incomplete');
    });

    test('a sample below the standard minimum', () {
      final r = gradeSample(
        sizeStd,
        Sample(sizesMm: sizes(5, 0), sampleUnits: 5, defectiveUnits: 0),
      );
      expect(r.missing, ['a sample of at least 10 units']);
    });

    test('more defective units than inspected', () {
      final r = gradeSample(
        sizeStd,
        Sample(sizesMm: sizes(20, 0), sampleUnits: 20, defectiveUnits: 21),
      );
      expect(r.outcome, Outcome.incomplete);
    });

    test('no moisture reading when the standard tests moisture', () {
      final r = gradeSample(
        dryStd,
        const Sample(sampleUnits: 100, defectiveUnits: 1),
      );
      expect(r.missing, ['a moisture reading']);
    });
  });

  group('moisture', () {
    test('the average of readings is compared exactly', () {
      // 13.9 + 14.1 = average 14.0: exactly at Class I limit.
      final r = gradeSample(
        dryStd,
        const Sample(
          moistureTenths: [139, 141],
          sampleUnits: 100,
          defectiveUnits: 2,
        ),
      );
      expect(r.gradeName, 'Class I');
      expect(
        r.trials.first.checks.first.observed,
        'average 14.00% (2 readings)',
      );
    });

    test('an average a hair over the limit fails', () {
      // 14.0, 14.0, 14.1 → 14.033…%: over 14.0, though it rounds to 14.0.
      final r = gradeSample(
        dryStd,
        const Sample(
          moistureTenths: [140, 140, 141],
          sampleUnits: 100,
          defectiveUnits: 0,
        ),
      );
      expect(r.gradeName, 'Class II');
      expect(
        r.trials.first.checks.first.observed,
        'average 14.03% (3 readings)',
      );
    });
  });

  group('price band', () {
    test('lot value is price per kg times weight, to the paisa', () {
      final r = gradeSample(
        sizeStd,
        Sample(sizesMm: sizes(20, 0), sampleUnits: 20, defectiveUnits: 0),
      );
      final p = priceBand(sizeStd, r, 412500)!; // 412.5 kg
      expect(p.perKgMinMinor, 2400);
      expect(p.lotMinMinor, 990000); // ₹9,900.00
      expect(p.lotMaxMinor, 1155000); // ₹11,550.00
    });

    test('rounds half a paisa up', () {
      final r = gradeSample(
        sizeStd,
        Sample(sizesMm: sizes(20, 0), sampleUnits: 20, defectiveUnits: 0),
      );
      // 1 g at 2400 paise/kg = 2.4 paise → 2
      expect(priceBand(sizeStd, r, 1)!.lotMinMinor, 2);
      // 2800 × 0.001 kg = 2.8 → 3
      expect(priceBand(sizeStd, r, 1)!.lotMaxMinor, 3);
    });

    test('no grade, no price', () {
      final r = gradeSample(
        sizeStd,
        const Sample(sampleUnits: 20, defectiveUnits: 0),
      );
      expect(priceBand(sizeStd, r, 1000), isNull);
    });
  });

  test('a result survives a JSON round trip', () {
    final r = gradeSample(
      sizeStd,
      Sample(sizesMm: sizes(17, 3), sampleUnits: 20, defectiveUnits: 1),
    );
    final back = GradeResult.fromJson(r.toJson());
    expect(back.toJson(), r.toJson());
    expect(back.gradeName, 'Grade II');
  });
}
