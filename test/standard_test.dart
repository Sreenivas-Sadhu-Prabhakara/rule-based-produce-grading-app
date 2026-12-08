import 'package:flutter_test/flutter_test.dart';
import 'package:produce_grader/domain/standard.dart';
import 'package:produce_grader/domain/templates.dart';

GradeStandard std(List<GradeRule> grades) => GradeStandard(
  id: 's',
  commodity: 'Test',
  source: 'test',
  currency: Currency.inr,
  grades: grades,
);

void main() {
  test('both templates are internally consistent', () {
    expect(exampleIndiaFresh('a').problems(), isEmpty);
    expect(examplePhilippinesDry('b').problems(), isEmpty);
  });

  test('templates say their numbers are placeholders', () {
    expect(exampleIndiaFresh('a').source, contains('check current rules'));
    expect(examplePhilippinesDry('b').source, contains('check current rules'));
  });

  test('a lower grade may not be stricter than the one above', () {
    final s = std(const [
      GradeRule(
        name: 'A',
        minSizeMm: 40,
        maxDefectPermille: 50,
        priceMinMinor: 100,
        priceMaxMinor: 200,
      ),
      GradeRule(
        name: 'B',
        minSizeMm: 45,
        maxDefectPermille: 30,
        priceMinMinor: 100,
        priceMaxMinor: 300,
      ),
    ]);
    final p = s.problems();
    expect(p, contains('B is stricter on size than A above it.'));
    expect(p, contains('B is stricter on defects than A above it.'));
    expect(p, contains('B can be paid more than A above it.'));
  });

  test('a lower grade may not add a test the upper grade lacks', () {
    final s = std(const [
      GradeRule(
        name: 'A',
        maxDefectPermille: 50,
        priceMinMinor: 1,
        priceMaxMinor: 2,
      ),
      GradeRule(
        name: 'B',
        maxDefectPermille: 80,
        maxMoistureTenths: 140,
        priceMinMinor: 1,
        priceMaxMinor: 2,
      ),
    ]);
    expect(s.problems(), ['B is stricter on moisture than A above it.']);
  });

  test('catches empty, duplicate, inverted and out-of-range grades', () {
    final s = std(const [
      GradeRule(name: 'A', priceMinMinor: 1, priceMaxMinor: 2),
      GradeRule(
        name: 'a',
        maxDefectPermille: 1200,
        priceMinMinor: 5,
        priceMaxMinor: 2,
      ),
    ]);
    final p = s.problems();
    expect(p, contains('A tests nothing; give it at least one limit.'));
    expect(p, contains('Two grades are called "a".'));
    expect(p, contains('a: the lowest price is above the highest.'));
    expect(p, contains('a: defect limit must be between 0% and 100%.'));
    expect(std(const []).problems(), contains('Add at least one grade.'));
  });

  test('survives a JSON round trip', () {
    final s = exampleIndiaFresh('x');
    final back = GradeStandard.fromJson(s.toJson());
    expect(back.toJson(), s.toJson());
  });

  test('describeGrade lists the tests and price', () {
    final g = exampleIndiaFresh('x').grades.first;
    expect(
      describeGrade(g, Currency.inr),
      'size ≥ 50 mm (≤ 5.0% under) · defects ≤ 3.0% · ₹24.00–₹28.00/kg',
    );
  });
}
