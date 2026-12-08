/// Everything the app keeps: the standards and the lot register.
library;

import 'grader.dart';
import 'lot.dart';
import 'standard.dart';

class Register {
  const Register({this.standards = const [], this.lots = const []});

  static const Register empty = Register();

  final List<GradeStandard> standards;

  /// Newest first.
  final List<Lot> lots;

  GradeStandard? standardById(String id) {
    for (final s in standards) {
      if (s.id == id) return s;
    }
    return null;
  }

  Lot? lotById(String id) {
    for (final l in lots) {
      if (l.id == id) return l;
    }
    return null;
  }

  /// Saves a standard. An edit to an existing one bumps its revision, so
  /// slips graded before and after the edit can be told apart.
  Register withStandard(GradeStandard s) {
    final old = standardById(s.id);
    final next = old == null ? s : s.copyWith(revision: old.revision + 1);
    return Register(
      standards: [
        for (final x in standards) x.id == s.id ? next : x,
        if (old == null) next,
      ],
      lots: lots,
    );
  }

  Register withoutStandard(String id) => Register(
    standards: [
      for (final s in standards)
        if (s.id != id) s,
    ],
    lots: lots,
  );

  /// Adds a new lot, or replaces the stored lot with the same id.
  Register withLot(Lot lot) => Register(
    standards: standards,
    lots: [
      lot,
      for (final l in lots)
        if (l.id != lot.id) l,
    ],
  );

  Register withoutLot(String id) => Register(
    standards: standards,
    lots: [
      for (final l in lots)
        if (l.id != id) l,
    ],
  );

  /// Lot ids are what farmers quote back in a dispute, so two lots may not
  /// share one (case and spacing ignored).
  bool lotIdTaken(String id) {
    final key = id.trim().toLowerCase();
    return lots.any((l) => l.id.trim().toLowerCase() == key);
  }

  RegisterSummary summary() {
    final byGrade = <String, int>{};
    var below = 0, incomplete = 0, disputed = 0, changed = 0;
    for (final l in lots) {
      final r = l.current.result;
      switch (r.outcome) {
        case Outcome.graded:
          byGrade[r.gradeName!] = (byGrade[r.gradeName!] ?? 0) + 1;
        case Outcome.belowGrade:
          below++;
        case Outcome.incomplete:
          incomplete++;
      }
      if (l.disputed) {
        disputed++;
        if (l.assessments.first.result.label != r.label) changed++;
      }
    }
    return RegisterSummary(
      lots: lots.length,
      byGrade: byGrade,
      belowGrade: below,
      incomplete: incomplete,
      regraded: disputed,
      changedOnRegrade: changed,
    );
  }

  Map<String, Object?> toJson() => {
    'version': 1,
    'standards': [for (final s in standards) s.toJson()],
    'lots': [for (final l in lots) l.toJson()],
  };

  static Register fromJson(Object? json) {
    if (json is! Map) throw const FormatException('register is not an object');
    final m = json.cast<String, Object?>();
    return Register(
      standards: [
        for (final s in m['standards'] as List? ?? const [])
          GradeStandard.fromJson((s as Map).cast<String, Object?>()),
      ],
      lots: [
        for (final l in m['lots'] as List? ?? const [])
          Lot.fromJson((l as Map).cast<String, Object?>()),
      ],
    );
  }
}

class RegisterSummary {
  const RegisterSummary({
    required this.lots,
    required this.byGrade,
    required this.belowGrade,
    required this.incomplete,
    required this.regraded,
    required this.changedOnRegrade,
  });

  final int lots;
  final Map<String, int> byGrade;
  final int belowGrade;
  final int incomplete;

  /// Lots with more than one assessment.
  final int regraded;

  /// Of those, how many ended on a different result from the first.
  final int changedOnRegrade;
}
