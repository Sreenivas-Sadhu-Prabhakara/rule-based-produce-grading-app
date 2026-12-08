/// A grade standard: the published rules a collection point grades against,
/// written out as numbers the app can check.
///
/// Every threshold is optional. A standard for onions may grade on size and
/// defects only; one for copra or paddy may grade on moisture and defects.
/// A threshold that is null is simply not part of that grade's test.
library;

import 'fixed.dart';

/// Supported money units. Prices are always held in the minor unit.
enum Currency {
  inr('₹', 'INR'),
  php('₱', 'PHP');

  const Currency(this.symbol, this.code);

  final String symbol;
  final String code;

  static Currency fromCode(Object? code) =>
      Currency.values.firstWhere((c) => c.code == code, orElse: () => inr);
}

/// One grade within a standard, e.g. "Grade I" or "Class I".
class GradeRule {
  const GradeRule({
    required this.name,
    this.minSizeMm,
    this.maxUndersizePermille = 0,
    this.maxMoistureTenths,
    this.maxDefectPermille,
    required this.priceMinMinor,
    required this.priceMaxMinor,
  });

  /// The grade designation printed on the slip.
  final String name;

  /// Smallest size, in millimetres, a unit may have to count as this grade.
  /// Null when the grade does not test size.
  final int? minSizeMm;

  /// How many units per thousand in the sample may be under [minSizeMm] and
  /// the lot still pass (the size tolerance). 100 means 10.0%.
  final int maxUndersizePermille;

  /// Highest average moisture, in tenths of a percent (145 = 14.5%).
  final int? maxMoistureTenths;

  /// Highest share of defective units, per thousand (50 = 5.0%).
  final int? maxDefectPermille;

  /// Price band for this grade, per kilogram, in minor units.
  final int priceMinMinor;
  final int priceMaxMinor;

  bool get testsSize => minSizeMm != null;
  bool get testsMoisture => maxMoistureTenths != null;
  bool get testsDefects => maxDefectPermille != null;

  GradeRule copyWith({
    String? name,
    int? Function()? minSizeMm,
    int? maxUndersizePermille,
    int? Function()? maxMoistureTenths,
    int? Function()? maxDefectPermille,
    int? priceMinMinor,
    int? priceMaxMinor,
  }) => GradeRule(
    name: name ?? this.name,
    minSizeMm: minSizeMm != null ? minSizeMm() : this.minSizeMm,
    maxUndersizePermille: maxUndersizePermille ?? this.maxUndersizePermille,
    maxMoistureTenths: maxMoistureTenths != null
        ? maxMoistureTenths()
        : this.maxMoistureTenths,
    maxDefectPermille: maxDefectPermille != null
        ? maxDefectPermille()
        : this.maxDefectPermille,
    priceMinMinor: priceMinMinor ?? this.priceMinMinor,
    priceMaxMinor: priceMaxMinor ?? this.priceMaxMinor,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'minSizeMm': minSizeMm,
    'maxUndersizePermille': maxUndersizePermille,
    'maxMoistureTenths': maxMoistureTenths,
    'maxDefectPermille': maxDefectPermille,
    'priceMinMinor': priceMinMinor,
    'priceMaxMinor': priceMaxMinor,
  };

  static GradeRule fromJson(Map<String, Object?> json) => GradeRule(
    name: json['name'] as String? ?? '',
    minSizeMm: json['minSizeMm'] as int?,
    maxUndersizePermille: json['maxUndersizePermille'] as int? ?? 0,
    maxMoistureTenths: json['maxMoistureTenths'] as int?,
    maxDefectPermille: json['maxDefectPermille'] as int?,
    priceMinMinor: json['priceMinMinor'] as int? ?? 0,
    priceMaxMinor: json['priceMaxMinor'] as int? ?? 0,
  );
}

/// A named set of grades for one commodity, best grade first.
class GradeStandard {
  const GradeStandard({
    required this.id,
    required this.commodity,
    required this.source,
    required this.currency,
    required this.grades,
    this.minSampleUnits = 1,
    this.revision = 1,
  });

  final String id;

  /// What is being graded, e.g. "Onion (bulb)".
  final String commodity;

  /// Where the numbers come from, in the grader's own words — the published
  /// standard's name and the date it was copied. Printed on every slip.
  final String source;

  final Currency currency;

  /// Best grade first. A lot gets the first grade whose every test it passes.
  final List<GradeRule> grades;

  /// The smallest sample the standard accepts; a smaller sample cannot be
  /// graded at all.
  final int minSampleUnits;

  /// Bumped on every edit, so a slip records which version of the rules it
  /// was graded against.
  final int revision;

  bool get testsSize => grades.any((g) => g.testsSize);
  bool get testsMoisture => grades.any((g) => g.testsMoisture);
  bool get testsDefects => grades.any((g) => g.testsDefects);

  GradeStandard copyWith({
    String? commodity,
    String? source,
    Currency? currency,
    List<GradeRule>? grades,
    int? minSampleUnits,
    int? revision,
  }) => GradeStandard(
    id: id,
    commodity: commodity ?? this.commodity,
    source: source ?? this.source,
    currency: currency ?? this.currency,
    grades: grades ?? this.grades,
    minSampleUnits: minSampleUnits ?? this.minSampleUnits,
    revision: revision ?? this.revision,
  );

  /// Problems that make the standard unusable or self-contradictory. Empty
  /// means it can be graded against.
  ///
  /// Grades must get no stricter as they go down the list: a lower grade
  /// that demanded a bigger size than the one above it would mean a lot could
  /// fail the better grade and still be refused the worse one for being too
  /// good, which is the arbitrary outcome the rules are meant to remove.
  List<String> problems() {
    final out = <String>[];
    if (commodity.trim().isEmpty) out.add('Name the commodity.');
    if (grades.isEmpty) out.add('Add at least one grade.');
    if (minSampleUnits < 1) out.add('The minimum sample must be at least 1.');
    final names = <String>{};
    for (var i = 0; i < grades.length; i++) {
      final g = grades[i];
      final label = g.name.trim().isEmpty ? 'Grade ${i + 1}' : g.name.trim();
      if (g.name.trim().isEmpty) out.add('$label has no name.');
      if (!names.add(g.name.trim().toLowerCase()) && g.name.trim().isNotEmpty) {
        out.add('Two grades are called "$label".');
      }
      if (!g.testsSize && !g.testsMoisture && !g.testsDefects) {
        out.add('$label tests nothing; give it at least one limit.');
      }
      if (g.priceMinMinor < 0 || g.priceMaxMinor < 0) {
        out.add('$label has a negative price.');
      }
      if (g.priceMinMinor > g.priceMaxMinor) {
        out.add('$label: the lowest price is above the highest.');
      }
      if (g.maxUndersizePermille < 0 || g.maxUndersizePermille > 1000) {
        out.add('$label: size tolerance must be between 0% and 100%.');
      }
      if (g.maxDefectPermille != null &&
          (g.maxDefectPermille! < 0 || g.maxDefectPermille! > 1000)) {
        out.add('$label: defect limit must be between 0% and 100%.');
      }
      if (g.maxMoistureTenths != null &&
          (g.maxMoistureTenths! < 0 || g.maxMoistureTenths! > 1000)) {
        out.add('$label: moisture limit must be between 0% and 100%.');
      }
      if (g.minSizeMm != null && g.minSizeMm! <= 0) {
        out.add('$label: minimum size must be above 0 mm.');
      }
      if (i == 0) continue;
      final up = grades[i - 1];
      final upLabel = up.name.trim().isEmpty ? 'Grade $i' : up.name.trim();
      if (_stricter(g.minSizeMm, up.minSizeMm, higherIsStricter: true) ||
          (g.minSizeMm != null &&
              up.minSizeMm != null &&
              g.minSizeMm == up.minSizeMm &&
              g.maxUndersizePermille < up.maxUndersizePermille)) {
        out.add('$label is stricter on size than $upLabel above it.');
      }
      if (_stricter(g.maxMoistureTenths, up.maxMoistureTenths)) {
        out.add('$label is stricter on moisture than $upLabel above it.');
      }
      if (_stricter(g.maxDefectPermille, up.maxDefectPermille)) {
        out.add('$label is stricter on defects than $upLabel above it.');
      }
      if (g.priceMaxMinor > up.priceMaxMinor) {
        out.add('$label can be paid more than $upLabel above it.');
      }
    }
    return out;
  }

  /// Whether the lower grade's limit is stricter than the upper grade's.
  /// A lower grade may drop a test entirely; it may not add one the upper
  /// grade does not have.
  static bool _stricter(
    int? lower,
    int? upper, {
    bool higherIsStricter = false,
  }) {
    if (lower == null) return false;
    if (upper == null) return true;
    return higherIsStricter ? lower > upper : lower < upper;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'commodity': commodity,
    'source': source,
    'currency': currency.code,
    'minSampleUnits': minSampleUnits,
    'revision': revision,
    'grades': [for (final g in grades) g.toJson()],
  };

  static GradeStandard fromJson(Map<String, Object?> json) => GradeStandard(
    id: json['id'] as String? ?? '',
    commodity: json['commodity'] as String? ?? '',
    source: json['source'] as String? ?? '',
    currency: Currency.fromCode(json['currency']),
    minSampleUnits: json['minSampleUnits'] as int? ?? 1,
    revision: json['revision'] as int? ?? 1,
    grades: [
      for (final g in (json['grades'] as List<Object?>? ?? const []))
        GradeRule.fromJson((g as Map).cast<String, Object?>()),
    ],
  );
}

/// One line describing a grade's tests, for lists and slips.
String describeGrade(GradeRule g, Currency currency) {
  final parts = <String>[];
  if (g.testsSize) {
    parts.add(
      'size ≥ ${g.minSizeMm} mm'
      '${g.maxUndersizePermille > 0 ? ' (≤ ${formatScaled(g.maxUndersizePermille, 1)}% under)' : ''}',
    );
  }
  if (g.testsMoisture) {
    parts.add('moisture ≤ ${formatScaled(g.maxMoistureTenths!, 1)}%');
  }
  if (g.testsDefects) {
    parts.add('defects ≤ ${formatScaled(g.maxDefectPermille!, 1)}%');
  }
  parts.add(
    '${formatMoney(g.priceMinMinor, currency.symbol)}–'
    '${formatMoney(g.priceMaxMinor, currency.symbol)}/kg',
  );
  return parts.join(' · ');
}
