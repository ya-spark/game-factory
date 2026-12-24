import 'package:flutter/material.dart';

import 'game_action.dart';
import 'game_keyboard.dart';
import 'key_labels.dart';
import '../remote/remote_control.dart';

/// The body of a game screen with keyboard play: a [GameKeyboard] around [child], and under it the
/// key hints (windows 600 dp and wider) for [hints]. An empty [hints] list shows no hint row.
class KeyedBody extends StatelessWidget {
  const KeyedBody({
    super.key,
    required this.onInput,
    required this.child,
    this.onRelease,
    this.hints = const [],
    this.words = const {},
    this.enabled = true,
    this.spaceGoesOn = false,
    this.shortcuts = const {},
    this.extraHints = const [],
    this.focusNode,
    this.remoteButtons = false,
    this.remoteStep,
    this.remoteMenu,
  });

  /// See [GameKeyboard.remoteButtons], [GameKeyboard.remoteStep] and [GameKeyboard.remoteMenu] (TV remote only).
  final bool remoteButtons;
  final Object? remoteStep;
  final List<RemoteOption> Function()? remoteMenu;

  /// The keyboard's own focus node (see [GameKeyboard.focusNode]); null: it makes one.
  final FocusNode? focusNode;

  /// Chips for the fixed keys of [shortcuts]: (key text, word).
  final List<(String, String)> extraHints;

  /// Fixed keys for the screen's own buttons (see [GameKeyboard.shortcuts]).
  final KeyShortcuts shortcuts;

  final void Function(GameInput input) onInput;
  final void Function(GameInput input)? onRelease;
  final List<GameAction> hints;

  /// Replaces the short word of a hint (see [KeyHints.words]).
  final Map<GameAction, String> words;
  final bool enabled;

  /// Space also goes on (see [KeyHints.spaceGoesOn]): pass true on intro, results and Next states.
  final bool spaceGoesOn;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = keyHintsFit(context);
    return GameKeyboard(
      onInput: onInput,
      onRelease: onRelease,
      enabled: enabled,
      shortcuts: shortcuts,
      focusNode: focusNode,
      remoteButtons: remoteButtons,
      remoteStep: remoteStep,
      remoteMenu: remoteMenu,
      child: !wide
          ? child
          // A TV: the hints lie over the foot of the game, inside the edge that some TVs cut off.
          : RemoteControl.on
          ? _overFoot(context)
          : Column(
              children: [
                Expanded(child: child),
                if (hints.isNotEmpty || extraHints.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: KeyHints(
                      actions: hints,
                      words: words,
                      spaceGoesOn: spaceGoesOn,
                      extra: extraHints,
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _overFoot(BuildContext context) {
    if (hints.isEmpty && extraHints.isEmpty) return child;
    final m = MediaQuery.of(context);
    final row = Center(
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0x99000000),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
          child: DefaultTextStyle.merge(
            style: const TextStyle(decoration: TextDecoration.none),
            child: KeyHints(
              actions: hints,
              words: words,
              spaceGoesOn: spaceGoesOn,
              extra: extraHints,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    );
    // Inside a page that already keeps away from the edge: the row goes under the game.
    if (m.padding.bottom == 0) {
      return Column(
        children: [
          Expanded(child: child),
          row,
        ],
      );
    }
    const room = 40.0;
    final edge = m.padding.copyWith(bottom: m.padding.bottom + room);
    return Stack(
      fit: StackFit.expand,
      children: [
        // The game keeps the strip free (it is part of the unsafe area) but still draws its background there.
        MediaQuery(
          data: m.copyWith(padding: edge, viewPadding: edge),
          child: child,
        ),
        Positioned(left: 0, right: 0, bottom: m.padding.bottom, child: row),
      ],
    );
  }
}
