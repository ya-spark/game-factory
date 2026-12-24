import 'package:flutter/foundation.dart';
import 'package:game_blockfall/blockfall.dart';
import 'package:tv_shell/tv_shell.dart';

/// The one player record of this TV. `adsRemoved` hides every ad button and makes Continue free.
class TvProfile extends ChangeNotifier implements BlockfallProfileStore {
  TvProfile(this._storage);
  final TvStorage _storage;

  SaveData _data = const SaveData(adsRemoved: true, vibrationOn: false);
  @override
  SaveData get data => _data;

  void load() {
    final saved = _storage.read(SaveData.fromJson);
    if (saved != null) {
      _data = saved.copyWith(adsRemoved: true, vibrationOn: false);
    }
  }

  Future<void> _commit(SaveData d) {
    _data = d;
    notifyListeners();
    return _storage.write(d.toJson());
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
    if (g.score > _data.bestScore) {
      await _commit(_data.copyWith(bestScore: g.score));
    }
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
  Future<void> setThemeIndex(int v) => _commit(_data.copyWith(themeIndex: v));
  @override
  Future<void> setPowerUps(Map<String, int> stock) {
    // The game screen also saves the stock while it is being removed, when listeners must not be told to rebuild.
    if (mapEquals(stock, _data.powerUps)) return Future.value();
    return _commit(_data.copyWith(powerUps: stock));
  }

  @override
  Future<void> setControls(ControlScheme v) =>
      _commit(_data.copyWith(controls: v));
  @override
  ControlScheme get controlScheme => ControlScheme.touch;
  @override
  bool get tipsEnabled => !_data.tipsOff;
  @override
  Future<void> setTipsEnabled(bool v) => _commit(_data.copyWith(tipsOff: !v));
}
