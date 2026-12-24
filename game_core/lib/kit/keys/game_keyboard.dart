import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../layout/tv_mode.dart';

import 'game_action.dart';
import 'game_key_map.dart';
import 'game_keys_scope.dart';
import 'key_ids.dart';
import 'key_labels.dart';
import '../remote/remote_control.dart';

/// A TV remote's own keys as the keyboard keys the games know: Select is Enter, Back is Esc, Play/Pause is Space.
LogicalKeyboardKey tvKey(LogicalKeyboardKey key) => switch (key) {
  LogicalKeyboardKey.select => LogicalKeyboardKey.enter,
  LogicalKeyboardKey.goBack => LogicalKeyboardKey.escape,
  LogicalKeyboardKey.mediaPlayPause => LogicalKeyboardKey.space,
  _ => key,
};

/// Turns key presses into [GameInput]s for a game, through the player's [GameKeyMap]. Wrap the
/// play area in it. It takes the focus, gets it back after a tap on a button, and lets
/// Ctrl, Alt and Meta shortcuts through to the browser.
///
/// [twoPlayer]: player 2's keys report player 2; otherwise they also work and report player 1.
class GameKeyboard extends StatefulWidget {
  const GameKeyboard({
    super.key,
    required this.child,
    required this.onInput,
    this.onRelease,
    this.twoPlayer = false,
    this.enabled = true,
    this.focusNode,
    this.shortcuts = const {},
    this.remoteButtons = false,
    this.remoteStep,
    this.remoteMenu,
  });

  final Widget child;

  /// TV remote only ([RemoteControl.on]): the screen is made of buttons right now (a menu, results), so the arrows move
  /// between them and OK presses one, instead of going to [onInput]. Back still arrives as the exit action.
  final bool remoteButtons;

  /// See [RemoteButtons.step].
  final Object? remoteStep;

  /// TV remote only: what Back offers during play, for the actions that have no key on a remote (hint, undo...). Back
  /// then opens a menu with Resume, these and Leave; Leave is what the exit action does. Null: Back leaves directly.
  final List<RemoteOption> Function()? remoteMenu;

  /// Fixed keys for a screen's own buttons that are not in the map (Backspace, H, L...): a key down
  /// (not a repeat) calls the callback, before the map is asked. Shown on the button with [withKey].
  final KeyShortcuts shortcuts;

  /// A mapped key went down (or repeats while held).
  final void Function(GameInput input) onInput;

  /// A mapped key came up (for games where holding a key means holding a direction).
  final void Function(GameInput input)? onRelease;

  final bool twoPlayer;

  /// False while a dialog or a text field should have the keys.
  final bool enabled;

  final FocusNode? focusNode;

  @override
  State<GameKeyboard> createState() => _GameKeyboardState();
}

class _GameKeyboardState extends State<GameKeyboard> {
  FocusNode? _own;
  FocusNode get _node =>
      widget.focusNode ?? (_own ??= FocusNode(debugLabel: 'GameKeyboard'));

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(GameKeyboard old) {
    super.didUpdateWidget(old);
    // TV remote: the buttons are gone and play begins, so the keys are the game's again.
    if (RemoteControl.on && old.remoteButtons && !widget.remoteButtons) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.enabled && !RemoteControl.buttonsActive) {
          _node.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChange);
    _own?.dispose();
    super.dispose();
  }

  /// A button that vanishes or a dialog that closes leaves no focus: take it back, so the keys
  /// keep working without a click. Only while this game is the page on top.
  void _onFocusChange() {
    final pf = FocusManager.instance.primaryFocus;
    if (pf == null || pf is FocusScopeNode) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reclaim());
    }
  }

  void _reclaim() {
    if (!mounted || !widget.enabled) return;
    // A TV remote is on a screen of buttons: they keep the focus.
    if (RemoteControl.on && RemoteControl.buttonsActive) return;
    final pf = FocusManager.instance.primaryFocus;
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (onTop && (pf == null || pf is FocusScopeNode)) _node.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!widget.enabled) return KeyEventResult.ignored;
    final hw = HardwareKeyboard.instance;
    if (hw.isControlPressed || hw.isAltPressed || hw.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final key = TvMode.of(context) ? tvKey(event.logicalKey) : event.logicalKey;
    final extra = widget.shortcuts[key];
    if (extra != null) {
      if (event is KeyDownEvent) extra();
      return KeyEventResult.handled;
    }
    final map = GameKeysScope.read(context);
    final input = map.resolve(
      key,
      twoPlayer: widget.twoPlayer,
      repeat: event is KeyRepeatEvent,
    );
    if (input == null) return KeyEventResult.ignored;
    final menu = widget.remoteMenu;
    if (RemoteControl.on &&
        menu != null &&
        !widget.remoteButtons &&
        input.action == GameAction.exit) {
      if (event is KeyDownEvent) _openRemoteMenu(menu(), input);
      return KeyEventResult.handled;
    }
    // On a screen of buttons a remote only presses the focused one; a key before the focus is there does nothing.
    if (RemoteControl.on &&
        widget.remoteButtons &&
        input.action != GameAction.exit) {
      return KeyEventResult.handled;
    }
    if (event is KeyUpEvent) {
      widget.onRelease?.call(input);
    } else {
      widget.onInput(input);
    }
    return KeyEventResult.handled;
  }

  void _openRemoteMenu(List<RemoteOption> options, GameInput exit) {
    showRemoteMenu(
      context,
      title: 'Menu',
      columns: options.length > 3 ? 2 : 1,
      options: [
        RemoteOption('Resume', () {}, icon: Icons.play_arrow_rounded),
        ...options,
        RemoteOption('Leave', () {
          if (mounted) widget.onInput(exit);
        }, icon: Icons.logout_rounded),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // A tap on a button moves the focus to it; take it back so the keys keep working.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerUp: (_) {
        if (mounted && widget.enabled) _node.requestFocus();
      },
      child: Focus(
        focusNode: _node,
        autofocus: true,
        onKeyEvent: _onKey,
        child: RemoteControl.on
            ? RemoteButtons(
                enabled: widget.remoteButtons,
                step: widget.remoteStep,
                child: widget.child,
              )
            : widget.child,
      ),
    );
  }
}

/// A row of key-cap chips with a short word each, for the foot of a game ("← →  move", "1-4  answer").
/// Shows the keys the player really has, so a remapped key reads right.
class KeyHints extends StatelessWidget {
  const KeyHints({
    super.key,
    required this.actions,
    this.player = 1,
    this.style,
    this.words = const {},
    this.spaceGoesOn = false,
    this.extra = const [],
  });

  /// Fixed keys that are not in the map, shown after the actions: (key text, word), for example
  /// ('L', 'leave') or ('H', 'hint').
  final List<(String, String)> extra;

  /// True where Space also does what the action key does (start, Next, leave): the action chip
  /// then reads "Enter / Space". False in play, where Space pauses (U2).
  final bool spaceGoesOn;

  /// Replaces the short word of an action (Door runner says "zap" for up and "slow" for down).
  final Map<GameAction, String> words;

  /// The actions to show, in order.
  final List<GameAction> actions;
  final int player;
  final TextStyle? style;

  static String _word(GameAction a) => switch (a) {
    GameAction.left || GameAction.right => 'move',
    GameAction.up => 'up',
    GameAction.down => 'down',
    GameAction.action => 'go',
    GameAction.pause => 'pause',
    GameAction.question => 'question',
    GameAction.exit => 'exit',
    _ => 'answer',
  };

  /// The hints on a TV: only what a remote has.
  Widget _remote(BuildContext context) {
    bool has(GameAction a) => actions.contains(a);
    final up = has(GameAction.up), down = has(GameAction.down);
    final pairUpDown = up && down && words[GameAction.down] == null;
    final style = (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
        .merge(this.style)
        .copyWith(fontSize: 14);
    final shown = <(String, String)>[
      if (has(GameAction.left) || has(GameAction.right))
        ('← →', words[GameAction.left] ?? 'move'),
      if (pairUpDown)
        ('↑ ↓', words[GameAction.up] ?? 'up / down')
      else ...[
        if (up) ('↑', words[GameAction.up] ?? _word(GameAction.up)),
        if (down) ('↓', words[GameAction.down] ?? _word(GameAction.down)),
      ],
      if (has(GameAction.action))
        ('OK', words[GameAction.action] ?? _word(GameAction.action)),
      ('Back', spaceGoesOn ? 'leave' : 'menu'),
    ];
    return Wrap(
      key: KeyIds.hints,
      spacing: 18,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (k, w) in shown)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              KeyCap(label: k),
              const SizedBox(width: 6),
              Text(w, style: style),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (RemoteControl.on) return _remote(context);
    final map = GameKeysScope.of(context);
    final theme = Theme.of(context);
    final base =
        style ?? theme.textTheme.bodySmall ?? const TextStyle(fontSize: 12);
    // Left and right read as one pair; the four answers as one range.
    final shown = <(String, String, GameAction)>[];
    bool has(GameAction a) => actions.contains(a);
    final picks = [
      GameAction.pick1,
      GameAction.pick2,
      GameAction.pick3,
      GameAction.pick4,
    ];
    final lastPick = picks.lastWhere(has, orElse: () => GameAction.pick1);
    String key(GameAction a) =>
        keyLabel(map.primaryOf(KeySlot(a, a.shared ? 0 : player)));
    for (final a in actions) {
      if (a == GameAction.right && has(GameAction.left)) {
        continue;
      }
      // Up and down read as one pair unless the game gives down its own word (Door runner: zap, slow).
      final pairUpDown =
          has(GameAction.up) &&
          has(GameAction.down) &&
          words[GameAction.down] == null;
      if (a == GameAction.down && pairUpDown) {
        continue;
      }
      if (a == GameAction.up && pairUpDown) {
        shown.add((
          '${key(GameAction.up)} ${key(GameAction.down)}',
          words[GameAction.up] ?? 'up / down',
          a,
        ));
        continue;
      }
      final laterPick =
          a.pickNumber != null &&
          a != GameAction.pick1 &&
          has(GameAction.pick1);
      if (laterPick) {
        continue;
      }
      if (a == GameAction.left && has(GameAction.right)) {
        shown.add((
          '${key(GameAction.left)} ${key(GameAction.right)}',
          words[GameAction.left] ?? 'move',
          a,
        ));
      } else if (a == GameAction.pick1 && lastPick != GameAction.pick1) {
        shown.add((
          '${key(GameAction.pick1)}-${key(lastPick)}',
          words[GameAction.pick1] ?? 'answer',
          a,
        ));
      } else if (a == GameAction.action && spaceGoesOn) {
        shown.add((
          '${key(a)} / ${key(GameAction.pause)}',
          words[a] ?? _word(a),
          a,
        ));
      } else {
        shown.add((key(a), words[a] ?? _word(a), a));
      }
    }
    return Wrap(
      key: KeyIds.hints,
      spacing: 14,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (k, w, a) in shown)
          Row(
            key: KeyIds.hint(a),
            mainAxisSize: MainAxisSize.min,
            children: [
              KeyCap(label: k),
              const SizedBox(width: 6),
              Text(
                w,
                style: base.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        for (final (k, w) in extra)
          Row(
            key: Key('keys.hint.extra.$k'),
            mainAxisSize: MainAxisSize.min,
            children: [
              KeyCap(label: k),
              const SizedBox(width: 6),
              Text(
                w,
                style: base.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
      ],
    );
  }
}

/// One key-cap chip.
class KeyCap extends StatelessWidget {
  const KeyCap({
    super.key,
    required this.label,
    this.highlight = false,
    this.accent,
  });

  final String label;

  /// Draws the chip as the one waiting for a key.
  final bool highlight;

  /// Overrides the outline colour (player 2 uses a second colour).
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final outline = highlight ? cs.tertiary : (accent ?? cs.outline);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: highlight ? cs.tertiary : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: outline, width: highlight ? 2 : 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: highlight ? cs.onTertiary : cs.onSurface,
        ),
      ),
    );
  }
}
