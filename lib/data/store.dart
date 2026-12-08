import 'package:flutter/foundation.dart';

import '../domain/grader.dart';
import '../domain/lot.dart';
import '../domain/register.dart';
import '../domain/standard.dart';
import '../domain/templates.dart';
import 'repository.dart';

/// Holds the register the app is showing and writes every change straight
/// to the phone. All grading lives in the domain; this class only decides
/// when to save and where ids and timestamps come from.
class GraderStore extends ChangeNotifier {
  GraderStore(this._repository, {DateTime Function()? clock})
    : _register = _repository.load(),
      _clock = clock ?? DateTime.now;

  final Repository _repository;
  final DateTime Function() _clock;

  Register _register;
  Register get register => _register;

  String? _saveError;
  String? get saveError => _saveError;

  bool get isPersistent => _repository.isPersistent;

  int _sequence = 0;
  String newId(String prefix) {
    _sequence++;
    final stamp = _clock().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(Register next) async {
    _register = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This phone would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  Uint8List? photo(String? sha256) =>
      sha256 == null ? null : _repository.photo(sha256);

  Future<GradeStandard> addTemplate({required bool philippines}) async {
    final id = newId('s');
    final s = philippines ? examplePhilippinesDry(id) : exampleIndiaFresh(id);
    await _commit(_register.withStandard(s));
    return _register.standardById(id)!;
  }

  /// Saves a standard if it has no problems; returns the problems otherwise.
  Future<List<String>> saveStandard(GradeStandard s) async {
    final problems = s.problems();
    if (problems.isEmpty) await _commit(_register.withStandard(s));
    return problems;
  }

  /// Graded lots keep their own copy of the rules, so removing a standard
  /// never changes an old slip.
  Future<void> deleteStandard(String id) =>
      _commit(_register.withoutStandard(id));

  /// Grades a new lot and adds it to the register. Returns null, and stores
  /// nothing, if the lot id is already used or the standard is unknown.
  Future<Lot?> gradeNewLot({
    required String lotId,
    required String farmer,
    required String collectionPoint,
    required int netGrams,
    required String standardId,
    required Sample sample,
    required String grader,
    Uint8List? photo,
  }) async {
    final standard = _register.standardById(standardId);
    final id = lotId.trim();
    if (standard == null || id.isEmpty || _register.lotIdTaken(id)) return null;
    if (netGrams <= 0) return null;
    final shell = Lot(
      id: id,
      farmer: farmer.trim(),
      collectionPoint: collectionPoint.trim(),
      netGrams: netGrams,
      assessments: const [],
    );
    final photoSha = await _storePhoto(photo);
    final lot = shell.withAssessment(
      assess(
        lot: shell,
        standard: standard,
        sample: sample,
        grader: grader,
        at: _clock(),
        photoSha256: photoSha,
      ),
    );
    await _commit(_register.withLot(lot));
    return lot;
  }

  /// Re-grades a lot on a fresh sample, keeping every earlier assessment.
  /// A reason is required: a re-grade without one is the unexplained change
  /// the register is there to prevent.
  Future<Lot?> regrade({
    required String lotId,
    required String standardId,
    required Sample sample,
    required String grader,
    required String reason,
    Uint8List? photo,
  }) async {
    final lot = _register.lotById(lotId);
    final standard = _register.standardById(standardId);
    if (lot == null || standard == null || reason.trim().isEmpty) return null;
    final photoSha = await _storePhoto(photo);
    final next = lot.withAssessment(
      assess(
        lot: lot,
        standard: standard,
        sample: sample,
        grader: grader,
        at: _clock(),
        photoSha256: photoSha,
        reason: reason,
      ),
    );
    await _commit(_register.withLot(next));
    return next;
  }

  Future<void> deleteLot(String lotId) async {
    final lot = _register.lotById(lotId);
    if (lot == null) return;
    final next = _register.withoutLot(lotId);
    await _commit(next);
    final stillUsed = {
      for (final l in next.lots)
        for (final a in l.assessments) a.photoSha256,
    };
    for (final a in lot.assessments) {
      final sha = a.photoSha256;
      if (sha != null && !stillUsed.contains(sha)) {
        await _repository.deletePhoto(sha);
      }
    }
  }

  Future<String?> _storePhoto(Uint8List? bytes) async {
    if (bytes == null || bytes.isEmpty) return null;
    final sha = sha256Hex(bytes);
    await _repository.savePhoto(sha, bytes);
    return sha;
  }
}
