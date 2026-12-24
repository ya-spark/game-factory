import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:game_core/engine/engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the TV app keeps on the device. The names of the first group are the ones the shared game adapters
/// (`scripts/arcade_adapters`) read, so those adapters are used unchanged.
@immutable
class ProfileData {
  const ProfileData({
    this.coins = 0,
    this.soundOn = true,
    this.masterVolume = 1.0,
    this.ambience = 'morning_birds',
    this.voiceOn = true,
    this.reduceMotion = false,
    this.readAloud = false,
    this.lastPlayDay = 0,
    this.streak = 0,
    this.bests = const {},
    this.year,
  });

  final int coins;
  final bool soundOn;
  final double masterVolume;

  /// The background sound, or `off`.
  final String ambience;
  final bool voiceOn;
  final bool reduceMotion;

  /// Read every question aloud by itself.
  final bool readAloud;
  final int lastPlayDay;
  final int streak;

  /// Best score by game id.
  final Map<String, int> bests;

  /// The school year chosen last (Craft apps).
  final int? year;

  /// There are no ads on TV: a second chance is free.
  bool get adsRemoved => true;

  /// No touch, no vibration and no first-play tips written for fingers.
  bool get vibrationOn => false;
  bool get leftHanded => false;
  bool get tipsOff => true;

  ProfileData copyWith({
    int? coins,
    bool? soundOn,
    double? masterVolume,
    String? ambience,
    bool? voiceOn,
    bool? reduceMotion,
    bool? readAloud,
    int? lastPlayDay,
    int? streak,
    Map<String, int>? bests,
    int? year,
  }) => ProfileData(
    coins: coins ?? this.coins,
    soundOn: soundOn ?? this.soundOn,
    masterVolume: masterVolume ?? this.masterVolume,
    ambience: ambience ?? this.ambience,
    voiceOn: voiceOn ?? this.voiceOn,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    readAloud: readAloud ?? this.readAloud,
    lastPlayDay: lastPlayDay ?? this.lastPlayDay,
    streak: streak ?? this.streak,
    bests: bests ?? this.bests,
    year: year ?? this.year,
  );

  Map<String, Object?> toJson() => {
    'v': 1,
    'coins': coins,
    'sound': soundOn,
    'volume': masterVolume,
    'ambience': ambience,
    'voice': voiceOn,
    'reduceMotion': reduceMotion,
    'readAloud': readAloud,
    'day': lastPlayDay,
    'streak': streak,
    'bests': bests,
    'year': ?year,
  };

  factory ProfileData.fromJson(Map<String, Object?> j) {
    const d = ProfileData();
    final bests = j['bests'];
    return ProfileData(
      coins: (j['coins'] as num?)?.toInt() ?? d.coins,
      soundOn: j['sound'] as bool? ?? d.soundOn,
      masterVolume: (j['volume'] as num?)?.toDouble() ?? d.masterVolume,
      ambience: j['ambience'] as String? ?? d.ambience,
      voiceOn: j['voice'] as bool? ?? d.voiceOn,
      reduceMotion: j['reduceMotion'] as bool? ?? d.reduceMotion,
      readAloud: j['readAloud'] as bool? ?? d.readAloud,
      lastPlayDay: (j['day'] as num?)?.toInt() ?? d.lastPlayDay,
      streak: (j['streak'] as num?)?.toInt() ?? d.streak,
      bests: {
        if (bests is Map)
          for (final e in bests.entries)
            if (e.value is num) '${e.key}': (e.value as num).toInt(),
      },
      year: (j['year'] as num?)?.toInt(),
    );
  }
}

/// Which extras of the shared games are on.
class RetentionConfig {
  const RetentionConfig();
  bool get streaks => true;
  bool get achievements => true;
}

/// The player's data on this TV: settings, coins earned in play, best scores and the learning progress of the Craft
/// apps. Everything stays on the device (shared preferences).
class ProfileStore extends ChangeNotifier {
  ProfileStore(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _data = _read(_key, ProfileData.fromJson) ?? const ProfileData();
    _progress =
        _read(_progressKey, ChildProgress.fromJson) ?? const ChildProgress();
  }

  static const _key = 'tv.profile';
  static const _progressKey = 'tv.progress';

  final SharedPreferences _prefs;
  final DateTime Function() _clock;
  late ProfileData _data;
  late ChildProgress _progress;

  ProfileData get data => _data;

  /// Answers, stars and topics of the Craft apps.
  ChildProgress get progress => _progress;
  final RetentionConfig retention = const RetentionConfig();

  /// A save that cannot be read (a cut-off write) counts as none: the app always starts.
  T? _read<T>(String key, T Function(Map<String, Object?>) parse) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return parse(Map<String, Object?>.from(jsonDecode(raw) as Map));
    } on Object catch (e) {
      debugPrint('Could not read $key: $e');
      return null;
    }
  }

  Future<void> _commit(ProfileData d) async {
    _data = d;
    notifyListeners();
    await _prefs.setString(_key, jsonEncode(d.toJson()));
  }

  Future<void> update(ProfileData Function(ProfileData d) change) =>
      _commit(change(_data));

  Future<void> setProgress(ChildProgress p) async {
    _progress = p;
    notifyListeners();
    await _prefs.setString(_progressKey, jsonEncode(p.toJson()));
  }

  // ---- coins: earned in play and spent in play, never bought -----------------------------------------------------

  Future<void> addCoins(int n) =>
      n <= 0 ? Future.value() : _commit(_data.copyWith(coins: _data.coins + n));

  Future<bool> spendCoins(int n) async {
    if (n < 0 || _data.coins < n) return false;
    await _commit(_data.copyWith(coins: _data.coins - n));
    return true;
  }

  // ---- best scores and the day streak ----------------------------------------------------------------------------

  /// The local date as a day number.
  int get today {
    final n = _clock();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }

  /// Days in a row with a game played, up to today or yesterday.
  int get displayStreak =>
      today - _data.lastPlayDay <= 1 && _data.lastPlayDay > 0
      ? _data.streak
      : 0;

  int bestOf(String gameId) => _data.bests[gameId] ?? 0;

  /// A game was opened: counts the day.
  Future<void> played() {
    final t = today;
    if (_data.lastPlayDay == t) return Future.value();
    return _commit(_data.copyWith(lastPlayDay: t, streak: displayStreak + 1));
  }

  Future<void> recordScore(String gameId, int score) {
    if (score <= bestOf(gameId)) return Future.value();
    return _commit(_data.copyWith(bests: {..._data.bests, gameId: score}));
  }

  bool get tipsEnabled => false;
  Future<void> setTipsEnabled(bool v) async {}
}
