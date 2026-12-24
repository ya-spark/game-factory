import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One JSON save per TV: players pass one remote around, so there are no accounts.
class TvStorage {
  TvStorage(this._prefs, this.key);
  final SharedPreferences _prefs;
  final String key;

  static Future<TvStorage> open(String key) async =>
      TvStorage(await SharedPreferences.getInstance(), key);

  /// The save, or null when there is none or it cannot be read.
  T? read<T>(T Function(Map<String, Object?> json) parse) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return parse(jsonDecode(raw) as Map<String, Object?>);
    } on Object catch (e) {
      debugPrint('save ignored: $e');
      return null;
    }
  }

  Future<void> write(Map<String, Object?> json) =>
      _prefs.setString(key, jsonEncode(json));
}
