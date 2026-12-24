import 'package:flutter/foundation.dart';
import 'package:game_block_puzzle/block_puzzle.dart';
import 'package:tv_shell/tv_shell.dart';

/// The one player record of this TV. `adsRemoved` hides every ad button and makes Continue free.
class TvProfile extends ChangeNotifier implements BlockPuzzleProfileStore {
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
  Future<void> removeCoins(int n) =>
      _commit(_data.copyWith(coins: (_data.coins - n).clamp(0, 1 << 30)));

  @override
  Future<bool> spendCoins(int n) async {
    if (_data.coins < n) return false;
    await _commit(_data.copyWith(coins: _data.coins - n));
    return true;
  }

  @override
  int itemCount(String key) => _data.itemCount(key);

  Map<String, int> _with(String key, int n) => {..._data.items, key: n};

  @override
  Future<void> addItem(String key, [int n = 1]) =>
      _commit(_data.copyWith(items: _with(key, itemCount(key) + n)));

  @override
  Future<bool> useItem(String key) async {
    if (itemCount(key) <= 0) return false;
    await _commit(_data.copyWith(items: _with(key, itemCount(key) - 1)));
    return true;
  }

  @override
  Future<bool> buyItem(String key) async {
    final boost = Boosts.byKey(key);
    if (boost == null || _data.coins < boost.price) return false;
    await _commit(
      _data.copyWith(
        coins: _data.coins - boost.price,
        items: _with(key, itemCount(key) + 1),
      ),
    );
    return true;
  }

  @override
  Future<void> setThemeIndex(int v) => v == _data.themeIndex
      ? Future.value()
      : _commit(_data.copyWith(themeIndex: v));
  @override
  bool get tipsEnabled => !_data.tipsOff;
  @override
  Future<void> setTipsEnabled(bool v) => _commit(_data.copyWith(tipsOff: !v));
}
