/// Lots, their assessments, and the evidence record that makes a grade
/// checkable after the fact.
///
/// A lot is never re-graded in place. A dispute adds a new assessment on top
/// of the old one, so the register shows the first grade, the re-grade, who
/// did each and why — the paper trail a disputed grade needs.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'grader.dart';
import 'standard.dart';

/// One grading of one lot: the sample, the rules used, the outcome, and a
/// fingerprint over all of it.
class Assessment {
  const Assessment({
    required this.at,
    required this.grader,
    required this.standard,
    required this.sample,
    required this.result,
    this.price,
    this.photoSha256,
    this.reason = '',
    required this.recordSha256,
  });

  final DateTime at;
  final String grader;

  /// A full copy of the standard as it stood when this lot was graded, so a
  /// later edit to the rules never changes what an old slip says.
  final GradeStandard standard;

  final Sample sample;
  final GradeResult result;
  final PriceBand? price;

  /// SHA-256 of the sample photo's bytes, if a photo was taken. The photo
  /// itself is kept separately; this ties it to the record.
  final String? photoSha256;

  /// Why this assessment was made: empty for the first, the dispute reason
  /// for a re-grade.
  final String reason;

  /// SHA-256 over the lot's identity and every field above.
  final String recordSha256;

  Map<String, Object?> body(Lot lot) => {
    'lot': lot.identity(),
    'at': at.toUtc().toIso8601String(),
    'grader': grader,
    'standard': standard.toJson(),
    'sample': sample.toJson(),
    'result': result.toJson(),
    'price': price?.toJson(),
    'photoSha256': photoSha256,
    'reason': reason,
  };

  Map<String, Object?> toJson() => {
    'at': at.toUtc().toIso8601String(),
    'grader': grader,
    'standard': standard.toJson(),
    'sample': sample.toJson(),
    'result': result.toJson(),
    'price': price?.toJson(),
    'photoSha256': photoSha256,
    'reason': reason,
    'recordSha256': recordSha256,
  };

  static Assessment fromJson(Map<String, Object?> json) => Assessment(
    at: DateTime.parse(json['at'] as String),
    grader: json['grader'] as String? ?? '',
    standard: GradeStandard.fromJson(_map(json['standard'])),
    sample: Sample.fromJson(_map(json['sample'])),
    result: GradeResult.fromJson(_map(json['result'])),
    price: json['price'] == null
        ? null
        : PriceBand.fromJson(_map(json['price'])),
    photoSha256: json['photoSha256'] as String?,
    reason: json['reason'] as String? ?? '',
    recordSha256: json['recordSha256'] as String? ?? '',
  );
}

class Lot {
  const Lot({
    required this.id,
    required this.farmer,
    required this.collectionPoint,
    required this.netGrams,
    required this.assessments,
  });

  /// Lot number as written on the bag tag or receipt.
  final String id;
  final String farmer;
  final String collectionPoint;

  /// Net weight of the lot, in grams.
  final int netGrams;

  /// Oldest first; the last one is the grade that stands.
  final List<Assessment> assessments;

  Assessment get current => assessments.last;
  bool get disputed => assessments.length > 1;

  Map<String, Object?> identity() => {
    'id': id,
    'farmer': farmer,
    'collectionPoint': collectionPoint,
    'netGrams': netGrams,
  };

  Lot withAssessment(Assessment a) => Lot(
    id: id,
    farmer: farmer,
    collectionPoint: collectionPoint,
    netGrams: netGrams,
    assessments: [...assessments, a],
  );

  Map<String, Object?> toJson() => {
    ...identity(),
    'assessments': [for (final a in assessments) a.toJson()],
  };

  static Lot fromJson(Map<String, Object?> json) => Lot(
    id: json['id'] as String? ?? '',
    farmer: json['farmer'] as String? ?? '',
    collectionPoint: json['collectionPoint'] as String? ?? '',
    netGrams: json['netGrams'] as int? ?? 0,
    assessments: [
      for (final a in json['assessments'] as List? ?? const [])
        Assessment.fromJson(_map(a)),
    ],
  );
}

Map<String, Object?> _map(Object? v) => (v as Map).cast<String, Object?>();

/// JSON with object keys sorted at every level, so the same record always
/// produces the same bytes and the same hash.
String canonicalJson(Object? value) => jsonEncode(_sorted(value));

Object? _sorted(Object? v) {
  if (v is Map) {
    final keys = v.keys.map((k) => '$k').toList()..sort();
    return {for (final k in keys) k: _sorted(v[k])};
  }
  if (v is List) return [for (final e in v) _sorted(e)];
  return v;
}

String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

/// Grades a sample and seals the result into an [Assessment] of [lot].
///
/// [lot] supplies the identity that goes into the fingerprint; pass the lot
/// as it will be stored (its own assessments do not matter here).
Assessment assess({
  required Lot lot,
  required GradeStandard standard,
  required Sample sample,
  required String grader,
  required DateTime at,
  String? photoSha256,
  String reason = '',
}) {
  final result = gradeSample(standard, sample);
  final unsealed = Assessment(
    at: at,
    grader: grader.trim(),
    standard: standard,
    sample: sample,
    result: result,
    price: priceBand(standard, result, lot.netGrams),
    photoSha256: photoSha256,
    reason: reason.trim(),
    recordSha256: '',
  );
  return Assessment(
    at: unsealed.at,
    grader: unsealed.grader,
    standard: standard,
    sample: sample,
    result: result,
    price: unsealed.price,
    photoSha256: photoSha256,
    reason: unsealed.reason,
    recordSha256: sha256Hex(utf8.encode(canonicalJson(unsealed.body(lot)))),
  );
}

/// Whether [a]'s fingerprint still matches its contents — false means the
/// stored record was edited after it was sealed.
bool verifyAssessment(Lot lot, Assessment a) =>
    sha256Hex(utf8.encode(canonicalJson(a.body(lot)))) == a.recordSha256;

/// Whether the grade itself still follows from the stored sample and rules:
/// re-runs the engine and compares. Catches a record whose outcome was
/// typed over even if someone also recomputed the hash.
bool regradeMatches(Assessment a) =>
    canonicalJson(gradeSample(a.standard, a.sample).toJson()) ==
    canonicalJson(a.result.toJson());
