import 'package:flutter/foundation.dart';
import 'package:game_wingy/wingy.dart';
import 'package:tv_shell/tv_shell.dart';

/// The one player record of this TV. No ads, no shop: coins come only from play.
class TvProfile extends ChangeNotifier implements WingyProfileStore {
  TvProfile(this._storage);
  final TvStorage _storage;

  // adsRemoved hides the phone app's "Remove ads" button.
  SaveData _data = const SaveData(adsRemoved: true, vibrationOn: false);
  @override
  SaveData get data => _data;

  void load() {
    final saved = _storage.read(SaveData.fromJson);
    if (saved != null) {
      _data = saved.copyWith(adsRemoved: true, vibrationOn: false);
    }
  }

  Future<void> _commit(SaveData d) async {
    _data = d;
    notifyListeners();
    await _storage.write(d.toJson());
  }

  @override
  int get displayStreak => 0;

  @override
  Future<void> saveGame(Map<String, Object?>? game) {
    if (game == null && _data.game == null) return Future.value();
    return _commit(
      game == null
          ? _data.copyWith(clearGame: true)
          : _data.copyWith(game: game),
    );
  }

  @override
  Future<List<AchievementDef>> recordGameFinished(GameSummary g) async {
    await _commit(
      _data.copyWith(
        coins: _data.coins + g.coins,
        bestScore: g.score > _data.bestScore ? g.score : null,
        paletteStart: nextPaletteStart(_data.paletteStart, g.score),
      ),
    );
    return const [];
  }

  @override
  Future<void> addCoins(int n) =>
      _commit(_data.copyWith(coins: _data.coins + n));

  @override
  Future<bool> spendCoins(int n) async {
    if (_data.coins < n) return false;
    await _commit(_data.copyWith(coins: _data.coins - n));
    return true;
  }

  @override
  bool ownsSkin(String id) => _data.ownedSkins.contains(id);
  @override
  String get equippedSkin => _data.equippedSkin;
  @override
  Future<bool> equipSkin(String id) async {
    if (!ownsSkin(id)) return false;
    await _commit(_data.copyWith(equippedSkin: id));
    return true;
  }

  @override
  int get dashRefills => _data.dashRefills;
  @override
  int get adRefillsLeft => 0;
  @override
  Future<bool> consumeDashRefill() async {
    if (_data.dashRefills <= 0) return false;
    await _commit(_data.copyWith(dashRefills: _data.dashRefills - 1));
    return true;
  }

  @override
  Future<bool> buyDashRefillWithCoins() async {
    if (!await spendCoins(WingyProfileStore.dashRefillCoinCost)) return false;
    await _commit(_data.copyWith(dashRefills: _data.dashRefills + 1));
    return true;
  }

  @override
  Future<bool> grantAdDashRefill() async => false;

  @override
  Future<void> setReduceMotion(bool v) =>
      _commit(_data.copyWith(reduceMotion: v));
  @override
  Future<void> setSfx(bool v) => _commit(_data.copyWith(sfxOn: v));
  @override
  bool get tipsEnabled => !_data.tipsOff;
  @override
  Future<void> setTipsEnabled(bool v) => _commit(_data.copyWith(tipsOff: !v));
}
