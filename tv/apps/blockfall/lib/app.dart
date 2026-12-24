import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:game_core/kit/layout/controls_help.dart';
import 'package:game_blockfall/blockfall.dart';
import 'package:tv_shell/tv_shell.dart';

import 'profile.dart';

abstract final class TvIds {
  static const play = Key('tv.home.play');
  static const best = Key('tv.home.best');
}

class BlockfallTvApp extends StatelessWidget {
  BlockfallTvApp({super.key, required TvProfile profile, required this.page})
    : services = TvServices(profile);

  final TvServices services;
  final PageBridge page;

  @override
  Widget build(BuildContext context) => BlockfallServicesScope(
    services: services,
    child: TvApp(
      title: 'Block Fall',
      seed: const Color(0xFF39D0F2),
      home: _Home(page: page),
    ),
  );
}

class _Home extends StatelessWidget {
  const _Home({required this.page});
  final PageBridge page;

  @override
  Widget build(BuildContext context) {
    final profile = BlockfallServicesScope.of(context).profile;
    return ListenableBuilder(
      listenable: profile,
      builder: (context, _) => TvMenu(
        title: 'Block Fall',
        background: const Color(0xFF0A1822),
        onBack: page.exitApp,
        header: Text(
          'Best ${profile.data.bestScore}    Coins ${profile.data.coins}',
          key: TvIds.best,
          style: const TextStyle(fontSize: 22, color: Color(0xFFFFE066)),
        ),
        footer: 'Select: drop    Up: rotate    Back: pause, hold and power-ups',
        items: [
          TvItem(
            key: TvIds.play,
            label: profile.data.game == null ? 'Play' : 'Continue your game',
            onSelect: () {
              page.startMeasuring('you play');
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const GameScreen()),
              );
            },
          ),
          TvItem(
            key: ControlsHelpIds.open,
            label: 'Controls',
            onSelect: () => showControls(context, blockfallControls),
          ),
        ],
      ),
    );
  }
}

/// What Block Fall asks of its container, answered for a TV: no ads, no sharing, no leaderboard. Purchases come later.
class TvServices
    implements
        BlockfallServices,
        BlockfallConfig,
        BlockfallAds,
        BlockfallLeaderboard,
        BlockfallAnalytics,
        BlockfallShare {
  TvServices(this.profile);

  @override
  final TvProfile profile;
  @override
  bool inRun = false;

  @override
  BlockfallConfig get config => this;
  @override
  BlockfallAds get ads => this;
  @override
  BlockfallLeaderboard get leaderboard => this;
  @override
  BlockfallAnalytics get analytics => this;
  @override
  BlockfallShare get share => this;

  @override
  String get displayName => 'Block Fall';
  @override
  String get leaderboardHighScore => '';
  @override
  bool get streaksEnabled => false;

  @override
  Future<bool> showRewarded(BlockfallAdPlacement placement) async => false;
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
