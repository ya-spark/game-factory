import 'package:flutter/material.dart';

import 'shell_types.dart';

/// One other game of the studio. [live] shows "Get it", else "Coming soon".
class ShellGame {
  const ShellGame({
    required this.id,
    required this.name,
    required this.tagline,
    required this.live,
    required this.onGet,
  });
  final String id;
  final String name;
  final String tagline;
  final bool live;
  final VoidCallback onGet;
}

/// "More games". No rewards of any kind for opening or installing another game.
class PhoneMoreGamesPage extends StatelessWidget {
  const PhoneMoreGamesPage({
    super.key,
    required this.games,
    required this.page,
    required this.panel,
    required this.barColor,
    required this.ink,
    required this.accent,
  });
  final List<ShellGame> games;
  final Wrap1 page;
  final Wrap1 panel;
  final Color barColor;
  final Color ink;
  final Color accent;

  static const _icons = {
    'blockpuzzle': (Color(0xFF2EC4B6), Icons.grid_view_rounded),
    'blockfall': (Color(0xFFFF8A3D), Icons.view_agenda_rounded),
    'wingy': (Color(0xFF4FC3F7), Icons.flutter_dash),
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('moreGames.screen'),
    appBar: AppBar(
      leading: const BackButton(key: Key('moreGames.back')),
      title: const Text(
        'More games',
        style: TextStyle(fontWeight: FontWeight.w900),
      ),
      backgroundColor: barColor,
      foregroundColor: Colors.white,
    ),
    body: page(
      ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'More from Active Mind Craft',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: ink,
              ),
            ),
          ),
          for (final g in games) _card(g),
        ],
      ),
    ),
  );

  Widget _card(ShellGame g) {
    final (color, icon) = _icons[g.id] ?? (accent, Icons.sports_esports);
    return KeyedSubtree(
      key: Key('moreGames.card.${g.id}'),
      child: panel(
        ListTile(
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white),
          ),
          title: Text(
            g.name,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          subtitle: Text(g.tagline),
          trailing: g.live
              ? FilledButton(
                  key: Key('moreGames.get.${g.id}'),
                  onPressed: g.onGet,
                  child: const Text('Get it'),
                )
              : const Text(
                  'Coming soon',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
        ),
      ),
    );
  }
}
