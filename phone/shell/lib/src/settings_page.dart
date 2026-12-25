import 'package:flutter/material.dart';
import 'package:game_core/kit/audio/audio.dart';

import 'shell_types.dart';

/// A switch setting.
class ShellSwitch {
  const ShellSwitch({
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.key,
  });
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? title;
  final String? subtitle;
  final Key? key;
}

/// Everything the settings screen shows, read again on every profile change.
/// A null entry hides that row.
class ShellSettings {
  const ShellSettings({
    required this.sound,
    required this.masterVolume,
    required this.onVolume,
    required this.ambience,
    required this.onAmbience,
    required this.voice,
    required this.leftHanded,
    required this.onLeftHanded,
    required this.handSubtitle,
    required this.vibration,
    required this.reminders,
    required this.tips,
    required this.appName,
    required this.releaseBuild,
    this.sfx,
    this.reduceMotion,
    this.extra = const [],
    this.onMoreGames,
    this.onShare,
    this.onPrivacyPolicy,
    this.onAdPrivacy,
    this.playGames,
  });

  final ShellSwitch sound;
  final double masterVolume;
  final ValueChanged<double> onVolume;
  final String ambience;
  final ValueChanged<String> onAmbience;
  final ShellSwitch voice;
  final ShellSwitch? sfx;
  final bool leftHanded;
  final ValueChanged<bool> onLeftHanded;
  final String handSubtitle;
  final ShellSwitch vibration;
  final ShellSwitch? reduceMotion;
  final ShellSwitch reminders;
  final ShellSwitch tips;

  /// The game's own settings (controls, ghost piece).
  final List<Widget> extra;
  final VoidCallback? onMoreGames;
  final VoidCallback? onShare;
  final VoidCallback? onPrivacyPolicy;
  final VoidCallback? onAdPrivacy;
  final ShellPlayGames? playGames;
  final String appName;
  final bool releaseBuild;
}

class ShellPlayGames {
  const ShellPlayGames({required this.signedInAs, required this.connect});

  /// The player's name when signed in, else null.
  final String? signedInAs;
  final Future<bool> Function() connect;
}

class PhoneSettingsPage extends StatelessWidget {
  const PhoneSettingsPage({
    super.key,
    required this.listenable,
    required this.settings,
    required this.page,
    required this.panel,
    required this.barColor,
    required this.ink,
  });
  final Listenable listenable;
  final ShellSettings Function(BuildContext context) settings;
  final Wrap1 page;
  final Wrap1 panel;
  final Color barColor;
  final Color ink;

  Widget _switch(ShellSwitch s, {Key? key, String? title, String? subtitle}) {
    final sub = s.subtitle ?? subtitle;
    return SwitchListTile(
      key: s.key ?? key,
      title: Text(s.title ?? title ?? ''),
      subtitle: sub == null ? null : Text(sub),
      value: s.value,
      onChanged: s.onChanged,
    );
  }

  Widget _link(Key key, IconData? icon, String title, VoidCallback onTap) =>
      panel(
        ListTile(
          key: key,
          leading: icon == null ? null : Icon(icon),
          title: Text(title),
          onTap: onTap,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Settings',
        style: TextStyle(fontWeight: FontWeight.w900),
      ),
      backgroundColor: barColor,
      foregroundColor: Colors.white,
    ),
    body: page(
      ListenableBuilder(
        listenable: listenable,
        builder: (context, _) {
          final s = settings(context);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: _rows(context, s),
          );
        },
      ),
    ),
  );

  List<Widget> _rows(BuildContext context, ShellSettings s) => [
    panel(
      Column(
        children: [
          _switch(
            s.sound,
            key: const Key('settings.sound'),
            title: 'Sound',
            subtitle: 'Master mute',
          ),
          ListTile(
            title: Text('Master volume: ${(s.masterVolume * 100).round()}%'),
            subtitle: Slider(
              key: const Key('settings.volume'),
              value: s.masterVolume,
              divisions: 20,
              onChanged: s.onVolume,
            ),
          ),
          _AmbienceRow(
            ambience: s.ambience,
            volume: s.masterVolume,
            onChanged: s.onAmbience,
            ink: ink,
          ),
          _switch(s.voice, key: const Key('settings.voice'), title: 'Voice'),
          if (s.sfx != null)
            _switch(s.sfx!, key: const Key('settings.sfx'), title: 'Effects'),
        ],
      ),
    ),
    panel(
      ListTile(
        title: const Text('Hand'),
        subtitle: Text(s.handSubtitle),
        trailing: SegmentedButton<bool>(
          key: const Key('settings.hand'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Right')),
            ButtonSegment(value: true, label: Text('Left')),
          ],
          selected: {s.leftHanded},
          onSelectionChanged: (v) => s.onLeftHanded(v.first),
        ),
      ),
    ),
    panel(_switch(s.vibration)),
    if (s.reduceMotion != null)
      panel(
        _switch(
          s.reduceMotion!,
          key: const Key('settings.reduceMotion'),
          title: 'Reduce motion',
          subtitle: 'No screen shake or parallax',
        ),
      ),
    panel(
      _switch(
        s.reminders,
        key: const Key('settings.reminders'),
        title: 'Daily reminder',
        subtitle: 'A local notification at 19:00',
      ),
    ),
    ...s.extra,
    panel(
      _switch(
        s.tips,
        key: const Key('settings.tips'),
        title: 'Show tips',
        subtitle: 'Small helpful cards now and then',
      ),
    ),
    if (s.onMoreGames != null)
      _link(
        const Key('settings.moreGames'),
        Icons.apps,
        'More games',
        s.onMoreGames!,
      ),
    if (s.onShare != null)
      _link(
        const Key('settings.shareApp'),
        Icons.share,
        'Share app',
        s.onShare!,
      ),
    if (s.onPrivacyPolicy != null)
      _link(
        const Key('settings.privacyPolicy'),
        Icons.privacy_tip,
        'Privacy policy',
        s.onPrivacyPolicy!,
      ),
    if (s.onAdPrivacy != null)
      _link(
        const Key('settings.privacy'),
        null,
        'Ad privacy options',
        s.onAdPrivacy!,
      ),
    if (s.playGames != null) _playGames(context, s.playGames!),
    panel(
      ListTile(
        title: Text(s.appName),
        subtitle: Text(
          s.releaseBuild ? 'Release build' : 'Debug build (test ads only)',
        ),
      ),
    ),
  ];

  Widget _playGames(BuildContext context, ShellPlayGames p) {
    final name = p.signedInAs;
    return panel(
      ListTile(
        key: const Key('settings.playGames'),
        title: const Text('Google Play Games'),
        subtitle: Text(
          name != null
              ? 'Signed in as $name. Progress is saved to your account.'
              : 'Sign in to keep your score and progress',
        ),
        trailing: name != null ? const Icon(Icons.check_circle) : null,
        onTap: name != null
            ? null
            : () async {
                final messenger = ScaffoldMessenger.of(context);
                if (!await p.connect()) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Could not sign in. Try again later.'),
                    ),
                  );
                }
              },
      ),
    );
  }
}

/// Background sound picker with a play button to hear a track before choosing it.
class _AmbienceRow extends StatefulWidget {
  const _AmbienceRow({
    required this.ambience,
    required this.volume,
    required this.onChanged,
    required this.ink,
  });
  final String ambience;
  final double volume;
  final ValueChanged<String> onChanged;
  final Color ink;

  @override
  State<_AmbienceRow> createState() => _AmbienceRowState();
}

class _AmbienceRowState extends State<_AmbienceRow> {
  final AmbiencePreview _preview = AmbiencePreview(tracks: ambienceTracks);

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Ink text on the white panel: the dark app theme would otherwise paint it light.
    final style = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w800,
      color: widget.ink,
    );
    return ListTile(
      title: const Text('Background sound'),
      subtitle: Row(
        children: [
          DropdownButton<String>(
            key: const Key('settings.ambience'),
            value: widget.ambience,
            isDense: true,
            style: style,
            dropdownColor: Colors.white,
            iconEnabledColor: widget.ink,
            items: [
              for (final t in ambienceTracks)
                DropdownMenuItem(
                  value: t.$1,
                  child: Text(t.$2, style: style),
                ),
            ],
            onChanged: (v) {
              if (v == null) return;
              widget.onChanged(v);
              if (_preview.playing != null) {
                _preview.stop().then((_) {
                  if (mounted) setState(() {});
                });
              }
            },
          ),
          IconButton(
            key: const Key('settings.ambience.preview'),
            tooltip: 'Preview',
            visualDensity: VisualDensity.compact,
            color: widget.ink,
            icon: Icon(
              _preview.playing == widget.ambience
                  ? Icons.stop_circle_outlined
                  : Icons.play_circle_outline,
            ),
            onPressed: widget.ambience == 'off'
                ? null
                : () async {
                    await _preview.toggle(widget.ambience, widget.volume);
                    if (mounted) setState(() {});
                  },
          ),
        ],
      ),
    );
  }
}
