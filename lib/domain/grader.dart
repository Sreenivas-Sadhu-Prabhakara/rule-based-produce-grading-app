/// The grading rule engine: measurements in, grade and price band out, with
/// every test written down so the farmer can see why.
library;

import 'fixed.dart';
import 'standard.dart';

/// What the grader measured on the sample drawn from a lot.
class Sample {
  const Sample({
    this.sizesMm = const [],
    this.moistureTenths = const [],
    required this.sampleUnits,
    required this.defectiveUnits,
    this.defectNote = '',
  });

  /// Size of each measured unit, in millimetres (diameter, length — whatever
  /// the standard sizes by).
  final List<int> sizesMm;

  /// Moisture meter readings, in tenths of a percent. Averaged.
  final List<int> moistureTenths;

  /// How many units were inspected for defects.
  final int sampleUnits;

  /// How many of those had at least one defect.
  final int defectiveUnits;

  /// Free text: which defects were seen (bruised, sprouted, insect damage...).
  final String defectNote;

  Map<String, Object?> toJson() => {
    'sizesMm': sizesMm,
    'moistureTenths': moistureTenths,
    'sampleUnits': sampleUnits,
    'defectiveUnits': defectiveUnits,
    'defectNote': defectNote,
  };

  static Sample fromJson(Map<String, Object?> json) => Sample(
    sizesMm: [for (final v in json['sizesMm'] as List? ?? const []) v as int],
    moistureTenths: [
      for (final v in json['moistureTenths'] as List? ?? const []) v as int,
    ],
    sampleUnits: json['sampleUnits'] as int? ?? 0,
    defectiveUnits: json['defectiveUnits'] as int? ?? 0,
    defectNote: json['defectNote'] as String? ?? '',
  );
}

enum Measure { size, moisture, defects }

/// One test of one grade against the sample.
class Check {
  const Check({
    required this.measure,
    required this.required,
    required this.observed,
    required this.passed,
  });

  final Measure measure;

  /// The limit, in words, e.g. "≤ 5.0% defective".
  final String required;

  /// What the sample showed, in words, e.g. "6.0% defective (3 of 50)".
  final String observed;

  final bool passed;

  Map<String, Object?> toJson() => {
    'measure': measure.name,
    'required': required,
    'observed': observed,
    'passed': passed,
  };

  static Check fromJson(Map<String, Object?> json) => Check(
    measure: Measure.values.byName(json['measure'] as String),
    required: json['required'] as String? ?? '',
    observed: json['observed'] as String? ?? '',
    passed: json['passed'] as bool? ?? false,
  );
}

/// The tests of one grade and whether the lot passed all of them.
class GradeTrial {
  const GradeTrial({required this.grade, required this.checks});

  final String grade;
  final List<Check> checks;

  bool get passed => checks.every((c) => c.passed);

  Map<String, Object?> toJson() => {
    'grade': grade,
    'checks': [for (final c in checks) c.toJson()],
  };

  static GradeTrial fromJson(Map<String, Object?> json) => GradeTrial(
    grade: json['grade'] as String? ?? '',
    checks: [
      for (final c in json['checks'] as List? ?? const [])
        Check.fromJson((c as Map).cast<String, Object?>()),
    ],
  );
}

enum Outcome {
  /// Passed every test of some grade.
  graded,

  /// Measured fully, but failed every grade: below grade / reject.
  belowGrade,

  /// The sample is missing something the standard needs; no grade given.
  incomplete,
}

class GradeResult {
  const GradeResult({
    required this.outcome,
    required this.trials,
    this.gradeIndex,
    this.missing = const [],
  });

  final Outcome outcome;

  /// Every grade tried, best first, stopping at the one awarded.
  final List<GradeTrial> trials;

  /// Index into the standard's grades of the grade awarded.
  final int? gradeIndex;

  /// For [Outcome.incomplete]: what has to be measured first.
  final List<String> missing;

  String? get gradeName =>
      gradeIndex == null ? null : trials[gradeIndex!].grade;

  /// Short label for lists: the grade, "Below grade" or "Incomplete".
  String get label => switch (outcome) {
    Outcome.graded => gradeName!,
    Outcome.belowGrade => 'Below grade',
    Outcome.incomplete => 'Incomplete',
  };

  Map<String, Object?> toJson() => {
    'outcome': outcome.name,
    'gradeIndex': gradeIndex,
    'missing': missing,
    'trials': [for (final t in trials) t.toJson()],
  };

  static GradeResult fromJson(Map<String, Object?> json) => GradeResult(
    outcome: Outcome.values.byName(json['outcome'] as String),
    gradeIndex: json['gradeIndex'] as int?,
    missing: [for (final m in json['missing'] as List? ?? const []) '$m'],
    trials: [
      for (final t in json['trials'] as List? ?? const [])
        GradeTrial.fromJson((t as Map).cast<String, Object?>()),
    ],
  );
}

/// Grades [sample] against [standard].
///
/// Grades are tried best first; the lot gets the first one whose every test
/// it passes. All comparisons are exact integer cross-multiplications, so a
/// sample sitting exactly on a limit passes it ("not more than 5%" means 5%
/// is allowed), and no rounding can move a lot across a line.
GradeResult gradeSample(GradeStandard standard, Sample sample) {
  final missing = <String>[];
  if (standard.grades.isEmpty) {
    missing.add('a standard with at least one grade');
  }
  if (standard.testsSize && sample.sizesMm.isEmpty) {
    missing.add('unit sizes');
  }
  if (standard.testsMoisture && sample.moistureTenths.isEmpty) {
    missing.add('a moisture reading');
  }
  if (standard.testsDefects && sample.sampleUnits <= 0) {
    missing.add('the number of units inspected');
  }
  if (sample.defectiveUnits < 0 || sample.defectiveUnits > sample.sampleUnits) {
    missing.add('a defect count between 0 and the units inspected');
  }
  final inspected = [
    sample.sampleUnits,
    if (standard.testsSize) sample.sizesMm.length,
  ].reduce((a, b) => a > b ? a : b);
  if (inspected < standard.minSampleUnits) {
    missing.add('a sample of at least ${standard.minSampleUnits} units');
  }
  if (missing.isNotEmpty) {
    return GradeResult(
      outcome: Outcome.incomplete,
      trials: const [],
      missing: missing,
    );
  }

  final trials = <GradeTrial>[];
  for (var i = 0; i < standard.grades.length; i++) {
    final trial = _try(standard.grades[i], sample);
    trials.add(trial);
    if (trial.passed) {
      return GradeResult(
        outcome: Outcome.graded,
        trials: trials,
        gradeIndex: i,
      );
    }
  }
  return GradeResult(outcome: Outcome.belowGrade, trials: trials);
}

GradeTrial _try(GradeRule g, Sample s) {
  final checks = <Check>[];
  if (g.testsSize) {
    final n = s.sizesMm.length;
    final under = s.sizesMm.where((mm) => mm < g.minSizeMm!).length;
    checks.add(
      Check(
        measure: Measure.size,
        required:
            'size ≥ ${g.minSizeMm} mm, at most '
            '${formatScaled(g.maxUndersizePermille, 1)}% undersize',
        observed:
            '${_pct(under, n)}% undersize ($under of $n), '
            'smallest ${_min(s.sizesMm)} mm',
        passed: under * 1000 <= g.maxUndersizePermille * n,
      ),
    );
  }
  if (g.testsMoisture) {
    final n = s.moistureTenths.length;
    final sum = s.moistureTenths.fold<int>(0, (a, b) => a + b);
    checks.add(
      Check(
        measure: Measure.moisture,
        required: 'moisture ≤ ${formatScaled(g.maxMoistureTenths!, 1)}%',
        observed:
            'average ${formatScaled(divRoundHalfUp(sum * 10, n), 2)}% '
            '($n reading${n == 1 ? '' : 's'})',
        passed: sum <= g.maxMoistureTenths! * n,
      ),
    );
  }
  if (g.testsDefects) {
    final n = s.sampleUnits;
    final bad = s.defectiveUnits;
    checks.add(
      Check(
        measure: Measure.defects,
        required: 'defective ≤ ${formatScaled(g.maxDefectPermille!, 1)}%',
        observed: '${_pct(bad, n)}% defective ($bad of $n)',
        passed: bad * 1000 <= g.maxDefectPermille! * n,
      ),
    );
  }
  return GradeTrial(grade: g.name, checks: checks);
}

/// count / total as a percentage with one decimal, rounded half-up.
String _pct(int count, int total) =>
    formatScaled(divRoundHalfUp(count * 1000, total), 1);

int _min(List<int> values) => values.reduce((a, b) => a < b ? a : b);

/// The money a lot is worth at its grade's price band, in minor units.
class PriceBand {
  const PriceBand({
    required this.perKgMinMinor,
    required this.perKgMaxMinor,
    required this.lotMinMinor,
    required this.lotMaxMinor,
  });

  final int perKgMinMinor;
  final int perKgMaxMinor;
  final int lotMinMinor;
  final int lotMaxMinor;

  Map<String, Object?> toJson() => {
    'perKgMinMinor': perKgMinMinor,
    'perKgMaxMinor': perKgMaxMinor,
    'lotMinMinor': lotMinMinor,
    'lotMaxMinor': lotMaxMinor,
  };

  static PriceBand fromJson(Map<String, Object?> json) => PriceBand(
    perKgMinMinor: json['perKgMinMinor'] as int? ?? 0,
    perKgMaxMinor: json['perKgMaxMinor'] as int? ?? 0,
    lotMinMinor: json['lotMinMinor'] as int? ?? 0,
    lotMaxMinor: json['lotMaxMinor'] as int? ?? 0,
  );
}

/// Price band for a graded lot of [netGrams]. Null when the lot has no grade.
/// Lot values are per-kg price × grams / 1000, rounded half-up to the paisa
/// or centavo.
PriceBand? priceBand(GradeStandard standard, GradeResult result, int netGrams) {
  final i = result.gradeIndex;
  if (i == null || i >= standard.grades.length || netGrams < 0) return null;
  final g = standard.grades[i];
  return PriceBand(
    perKgMinMinor: g.priceMinMinor,
    perKgMaxMinor: g.priceMaxMinor,
    lotMinMinor: divRoundHalfUp(g.priceMinMinor * netGrams, 1000),
    lotMaxMinor: divRoundHalfUp(g.priceMaxMinor * netGrams, 1000),
  );
}
