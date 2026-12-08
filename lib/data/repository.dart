import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/register.dart';

/// Reads and writes the register and the sample photos to the phone's own
/// storage. One JSON document for the register; one entry per photo, keyed
/// by the photo's SHA-256 so the record and the picture cannot drift apart.
///
/// There is no server and no sync. Nothing in this class opens a socket.
class Repository {
  Repository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that would not hand over its storage: the app still grades,
  /// it just cannot keep anything, and says so.
  Repository.unavailable() : _prefs = null;

  static const String registerKey = 'grader.register.v1';
  static const String photoPrefix = 'grader.photo.';

  final SharedPreferences? _prefs;

  // Photos held in memory when storage is unavailable (and in tests).
  final Map<String, Uint8List> _memoryPhotos = {};

  bool get isPersistent => _prefs != null;

  /// A missing or unreadable register opens as empty rather than failing,
  /// but the raw text is left in place so it is not overwritten until the
  /// grader saves something new.
  Register load() {
    final raw = _prefs?.getString(registerKey);
    if (raw == null || raw.isEmpty) return Register.empty;
    try {
      return Register.fromJson(jsonDecode(raw));
    } on Object {
      return Register.empty;
    }
  }

  Future<bool> save(Register register) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(registerKey, jsonEncode(register.toJson()));
  }

  // shortcut: photos live base64-encoded in key-value storage, fine for a few
  // hundred downscaled pictures; move to files on disk if a centre keeps more.
  Future<bool> savePhoto(String sha256, Uint8List bytes) async {
    final prefs = _prefs;
    if (prefs == null) {
      _memoryPhotos[sha256] = bytes;
      return false;
    }
    return prefs.setString('$photoPrefix$sha256', base64Encode(bytes));
  }

  Uint8List? photo(String sha256) {
    final raw = _prefs?.getString('$photoPrefix$sha256');
    if (raw == null) return _memoryPhotos[sha256];
    try {
      return base64Decode(raw);
    } on FormatException {
      return null;
    }
  }

  Future<void> deletePhoto(String sha256) async {
    _memoryPhotos.remove(sha256);
    await _prefs?.remove('$photoPrefix$sha256');
  }
}
