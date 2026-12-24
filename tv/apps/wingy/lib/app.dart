import 'package:flutter/material.dart';
import 'package:game_core/kit/layout/controls_help.dart';
import 'package:game_wingy/wingy.dart';
import 'package:tv_shell/tv_shell.dart';

import 'profile.dart';
import 'self_playing_game.dart';
import 'services.dart';

abstract final class TvIds {
  static const play = Key('tv.home.play');
  static const measure = Key('tv.home.measure');
  static const best = Key('tv.home.best');
}

class WingyTvApp extends StatelessWidget {
  WingyTvApp({super.key, required TvProfile profile, required this.page})
    : services = TvWingyServices(profile);

  final TvWingyServices services;
  final PageBridge page;

  @override
  Widget build(BuildContext context) => WingyServicesScope(
    services: services,
    child: TvApp(
      title: 'Wingy',
      home: _Home(page: page),
    ),
  );
}

class _Home extends StatelessWidget {
  const _Home({required this.page});
  final PageBridge page;

  void _play(BuildContext context, String label, {WingyGame? game}) {
    page.startMeasuring(label);
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => GameScreen(game: game)));
  }

  @override
  Widget build(BuildContext context) {
    final profile = WingyServicesScope.of(context).profile;
    return ListenableBuilder(
      listenable: profile,
      builder: (context, _) => TvMenu(
        title: 'Wingy',
        onBack: page.exitApp,
        header: Text(
          'Best ${profile.data.bestScore}',
          key: TvIds.best,
          style: const TextStyle(fontSize: 22, color: Color(0xFFFFE066)),
        ),
        footer: 'Select: flap    Down: dash    Back: pause',
        items: [
          TvItem(
            key: TvIds.play,
            label: 'Play',
            onSelect: () => _play(context, 'you play'),
          ),
          TvItem(
            key: TvIds.measure,
            label: 'Speed test (plays itself)',
            onSelect: () => _play(
              context,
              'plays itself',
              game: SelfPlayingGame(run: WingyRun()),
            ),
          ),
          TvItem(
            key: ControlsHelpIds.open,
            label: 'Controls',
            onSelect: () => showControls(context, wingyControls),
          ),
        ],
      ),
    );
  }
}
