import 'dart:typed_data';

import 'package:game_wingy/wingy.dart';

import 'profile.dart';

/// What Wingy asks of its container, answered for a TV: no ads, no sharing, no leaderboard.
class TvWingyServices
    implements
        WingyServices,
        WingyConfig,
        WingyAds,
        WingyLeaderboard,
        WingyAnalytics,
        WingyShare {
  TvWingyServices(this.profile);

  @override
  final TvProfile profile;
  @override
  bool inRun = false;

  @override
  WingyConfig get config => this;
  @override
  WingyAds get ads => this;
  @override
  WingyLeaderboard get leaderboard => this;
  @override
  WingyAnalytics get analytics => this;
  @override
  WingyShare get share => this;

  @override
  String get displayName => 'Wingy';
  @override
  String get leaderboardHighScore => '';

  /// Continue is free on TV; a Dash Refill is not given away.
  @override
  Future<bool> rewarded(WingyAdPlacement placement) async =>
      placement == WingyAdPlacement.revive;
  @override
  Future<bool> showRewarded(WingyAdPlacement placement) => rewarded(placement);
  @override
  Future<void> maybeShowInterstitialAfterGameOver() async {}
  @override
  Future<void> submitScore(String leaderboardId, int score) async {}
  @override
  Future<void> unlockAchievement(String achievementId) async {}
  @override
  void logEvent(String name, [Map<String, Object?> params = const {}]) {}
  @override
  Future<void> shareScore({required int score, Uint8List? image}) async {}
}
