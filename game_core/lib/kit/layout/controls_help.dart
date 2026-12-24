import 'package:flutter/material.dart';

import '../keys/game_action.dart';
import '../keys/game_keyboard.dart';
import '../keys/key_labels.dart';
import 'tv_mode.dart';

/// One thing a player can do, and how on each kind of device. A null means that device cannot (or need not) do it.
class ControlHelp {
  const ControlHelp(this.action, {this.remote, this.keys, this.touch});
  final String action;

  /// TV remote buttons.
  final String? remote;

  /// Keyboard keys (laptop, desktop, big tablet).
  final String? keys;

  /// Touch gestures and on-screen buttons (phones).
  final String? touch;
}

enum ControlDevice { remote, keyboard, touch }

/// The controls a player on this screen has: a TV's remote, a keyboard where keyboard tips show, else touch.
ControlDevice controlDevice(BuildContext context) => TvMode.of(context)
    ? ControlDevice.remote
    : keyHintsVisible(context)
    ? ControlDevice.keyboard
    : ControlDevice.touch;

abstract final class ControlsHelpIds {
  static const open = Key('controls.open');
  static const dialog = Key('controls.dialog');
  static const close = Key('controls.close');
}

/// Shows how to play with this device's own buttons, keys or gestures. Select, Enter, Back or Esc close it.
Future<void> showControls(BuildContext context, List<ControlHelp> controls) {
  final device = controlDevice(context);
  final rows = [
    for (final c in controls)
      if (switch (device) {
            ControlDevice.remote => c.remote,
            ControlDevice.keyboard => c.keys,
            ControlDevice.touch => c.touch,
          }
          case final how?)
        (c.action, how),
  ];
  const text = TextStyle(fontSize: 18, color: Colors.white);
  return showDialog<void>(
    context: context,
    builder: (ctx) => GameKeyboard(
      onInput: (i) {
        if (i.repeat) return;
        if (i.action == GameAction.action ||
            i.action == GameAction.exit ||
            i.action == GameAction.pause) {
          Navigator.pop(ctx);
        }
      },
      child: Dialog(
        key: ControlsHelpIds.dialog,
        backgroundColor: const Color(0xF7140B2B),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                const Text(
                  'Controls',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                for (final (action, how) in rows)
                  Row(
                    spacing: 16,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(action, style: text)),
                      Expanded(
                        child: Text(
                          how,
                          style: text.copyWith(
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFFFE066),
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 4),
                // Highlighted: it is the only button, so Select presses it.
                FilledButton(
                  key: ControlsHelpIds.close,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF140B2B),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
