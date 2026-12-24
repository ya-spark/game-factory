import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:game_core/kit/layout/controls_help.dart';
import 'package:game_block_puzzle/block_puzzle.dart';
import 'package:tv_shell/tv_shell.dart';

import 'profile.dart';

abstract final class TvIds {
  static const play = Key('tv.home.play');
  static const best = Key('tv.home.best');
}

class BlockPuzzleTvApp extends StatelessWidget {
  BlockPuzzleTvApp({super.key, required TvProfile profile, required this.page})
    : services = TvServices(profile);

  final TvServices services;
  final PageBridge page;

  @override
  Widget build(BuildContext context) => BlockPuzzleServicesScope(
    services: services,
    child: TvApp(
      title: 'Block Puzzle',
      home: _Home(page: page),
    ),
  );
}

class _Home extends StatelessWidget {
  const _Home({required this.page});
  final PageBridge page;

  @override
  Widget build(BuildContext context) {
    final profile = BlockPuzzleServicesScope.of(context).profile;
    return ListenableBuilder(
      listenable: profile,
      builder: (context, _) => TvMenu(
        title: 'Block Puzzle',
        background: const Color(0xFF140B2B),
        onBack: page.exitApp,
        header: Text(
          'Best ${profile.data.bestScore}    Coins ${profile.data.coins}',
          key: TvIds.best,
          style: const TextStyle(fontSize: 22, color: Color(0xFFFFE066)),
        ),
        footer: 'Arrows: choose and move    Select: pick up and place    Back: put down, boosts',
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
            onSelect: () => showControls(context, blockPuzzleControls),
          ),
        ],
      ),
    );
  }
}

/// What Block Puzzle asks of its container, answered for a TV: no ads, no sharing, no leaderboard. Purchases come later.
class TvServices
    implements
        BlockPuzzleServices,
        BlockPuzzleConfig,
        BlockPuzzleAds,
        BlockPuzzleLeaderboard,
        BlockPuzzleAnalytics,
        BlockPuzzleShare {
  TvServices(this.profile);

  @override
  final TvProfile profile;
  @override
  bool inRun = false;

  @override
  BlockPuzzleConfig get config => this;
  @override
  BlockPuzzleAds get ads => this;
  @override
  BlockPuzzleLeaderboard get leaderboard => this;
  @override
  BlockPuzzleAnalytics get analytics => this;
  @override
  BlockPuzzleShare get share => this;

  @override
  String get displayName => 'Block Puzzle';
  @override
  String get leaderboardHighScore => '';
  @override
  bool get streaksEnabled => false;

  @override
  Future<bool> showRewarded(BlockPuzzleAdPlacement placement) async => false;
  @override
  Future<void> maybeShowInterstitialAfterGameOver() async {}
  @override
  Widget buildBanner() => const SizedBox.shrink();
  @override
  Future<void> submitScore(String leaderboardId, int score) async {}
  @override
  Future<void> unlockAchievement(String achievementId) async {}
  @override
  void logEvent(String name, [Map<String, Object?> params = const {}]) {}
  @override
  Future<void> shareScore({required int score, Uint8List? image}) async {}
}
