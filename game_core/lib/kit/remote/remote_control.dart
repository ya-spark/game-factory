/// Playing with a TV remote: arrows, OK and Back, nothing else (no letters, no numbers, no pointer).
///
/// A TV container sets [RemoteControl.on] once, before the first frame. It also turns the remote's own keys into the
/// keys the games already know: OK is Enter and Back is Escape. A phone, tablet or web container leaves it off, and
/// then every widget here is a plain pass-through: nothing changes for them.
///
/// What a game does with it:
///  * play that uses arrows and Enter needs nothing;
///  * a screen made of buttons (menu, results, a choice) is wrapped in [RemoteButtons], or passes `remoteButtons: true`
///    to its `GameKeyboard`: arrows then move between the buttons and OK presses one;
///  * an action that has a key of its own (hint, undo, hold, a digit) is offered in [showRemoteMenu] or as an option of
///    [RemotePause].
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class RemoteControl {
  /// True when the container is played with a TV remote.
  static bool on = false;

  static final Set<_RemoteButtonsState> _areas = {};

  /// True while a [RemoteButtons] area of the page on top holds the focus; the game's key listener then leaves it alone.
  static bool get buttonsActive => _areas.any((a) => a._holds);
}

/// Words for the way the game is played here: [touch] on a phone or the web, [remote] on a TV.
String forRemote(String touch, String remote) =>
    RemoteControl.on ? remote : touch;

/// One thing to choose in a remote menu.
class RemoteOption {
  const RemoteOption(this.label, this.onPick, {this.icon, this.enabled = true});

  final String label;
  final VoidCallback onPick;
  final IconData? icon;
  final bool enabled;
}

/// Lets the arrows move between the buttons in [child] and OK press the focused one, also inside a game's key listener
/// (which would otherwise take those keys). The first main (filled) button gets the focus, or else the
/// first button, and gets it again when the focused one
/// disappears or [step] changes. With the remote off, or [enabled] false, the keys go to the game as usual.
class RemoteButtons extends StatefulWidget {
  const RemoteButtons({
    super.key,
    required this.child,
    this.enabled = true,
    this.step,
  });

  final Widget child;
  final bool enabled;

  /// What the buttons belong to (a phase, a question number): a new value puts the focus on the first button again.
  final Object? step;

  @override
  State<RemoteButtons> createState() => _RemoteButtonsState();
}

class _RemoteButtonsState extends State<RemoteButtons> {
  final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'RemoteButtons');
  bool _asked = false;

  bool get _onTop => mounted && (ModalRoute.of(context)?.isCurrent ?? true);
  bool get _holds => RemoteControl.on && widget.enabled && _onTop;

  static const Map<ShortcutActivator, Intent> _keys = {
    SingleActivator(LogicalKeyboardKey.arrowLeft): DirectionalFocusIntent(
      TraversalDirection.left,
    ),
    SingleActivator(LogicalKeyboardKey.arrowRight): DirectionalFocusIntent(
      TraversalDirection.right,
    ),
    SingleActivator(LogicalKeyboardKey.arrowUp): DirectionalFocusIntent(
      TraversalDirection.up,
    ),
    SingleActivator(LogicalKeyboardKey.arrowDown): DirectionalFocusIntent(
      TraversalDirection.down,
    ),
    SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false):
        ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.select, includeRepeats: false):
        ActivateIntent(),
  };

  @override
  void initState() {
    super.initState();
    if (!RemoteControl.on) return;
    RemoteControl._areas.add(this);
    FocusManager.instance.addListener(_focusChanged);
    _askFirst(reset: true);
  }

  @override
  void didUpdateWidget(RemoteButtons old) {
    super.didUpdateWidget(old);
    if (old.step != widget.step || old.enabled != widget.enabled) {
      _askFirst(reset: true);
    }
  }

  @override
  void dispose() {
    if (RemoteControl._areas.remove(this)) {
      FocusManager.instance.removeListener(_focusChanged);
    }
    _scope.dispose();
    super.dispose();
  }

  void _focusChanged() {
    final f = FocusManager.instance.primaryFocus;
    if (f == null || f is FocusScopeNode) _askFirst();
  }

  /// After the frame (the buttons are laid out by then): focus the first button, unless one has it already.
  void _askFirst({bool reset = false}) {
    if (!RemoteControl.on || (_asked && !reset)) return;
    _asked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _asked = false;
      if (!mounted || !_holds) return;
      final now = _scope.focusedChild;
      if (!reset && now != null && now.hasPrimaryFocus) return;
      final buttons = _scope.traversalDescendants.toList();
      if (buttons.isEmpty) {
        // They may still be on their way in (a panel that fades in): look again after the next frame, if there is one.
        _asked = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _asked = false;
          if (mounted) _askFirst();
        });
        return;
      }
      final shown = buttons.where((n) => n.context != null).toList();
      final first = _best(shown).fold<FocusNode?>(null, (best, n) {
        if (best == null) return n;
        final a = n.rect, b = best.rect;
        final above = a.top < b.top - 8;
        final sameRow = (a.top - b.top).abs() <= 8;
        return above || (sameRow && a.left < b.left) ? n : best;
      });
      if (first == null) return;
      first.requestFocus();
      Scrollable.ensureVisible(
        first.context!,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// The buttons that may get the focus first: the ones marked with [RemoteFirst], or else the filled ones (the main
  /// thing to do on a screen), or else all.
  static List<FocusNode> _best(List<FocusNode> shown) {
    final marked = <FocusNode>[], filled = <FocusNode>[];
    for (final n in shown) {
      n.context!.visitAncestorElements((e) {
        final w = e.widget;
        if (w is RemoteFirst) marked.add(n);
        if (w is FilledButton) filled.add(n);
        return w is! RemoteFirst && w is! FocusScope;
      });
    }
    return marked.isNotEmpty ? marked : (filled.isNotEmpty ? filled : shown);
  }

  /// Moves the focus; where there is no button that way, scrolls the text instead (a long result or lesson).
  void _move(TraversalDirection d) {
    final f = FocusManager.instance.primaryFocus;
    if (f == null) return;
    // Text that was scrolled down beside the buttons goes back up before the focus leaves for a button above it.
    if (d == TraversalDirection.up) {
      final text = _scrollable(f.context);
      final around = Scrollable.maybeOf(f.context!, axis: Axis.vertical);
      if (text != null && text != around && text.position.pixels > 0) {
        _scroll(text.position, -1);
        return;
      }
    }
    if (f.focusInDirection(d)) return;
    final sign = switch (d) {
      TraversalDirection.up => -1,
      TraversalDirection.down => 1,
      _ => 0,
    };
    if (sign == 0) return;
    final at = _scrollable(f.context)?.position;
    if (at != null) _scroll(at, sign);
  }

  void _scroll(ScrollPosition at, int sign) {
    final to = (at.pixels + sign * 160).clamp(0.0, at.maxScrollExtent);
    at.animateTo(
      to,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
    );
  }

  /// The scrolling part around the focused button, or else the first one on this screen that can scroll.
  ScrollableState? _scrollable(BuildContext? from) {
    bool ok(ScrollableState? s) =>
        s != null &&
        s.position.axis == Axis.vertical &&
        s.position.maxScrollExtent > 0;
    if (from != null) {
      final near = Scrollable.maybeOf(from, axis: Axis.vertical);
      if (ok(near)) return near;
    }
    ScrollableState? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is ScrollableState) {
        final s = e.state as ScrollableState;
        if (ok(s)) {
          found = s;
          return;
        }
      }
      e.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  @override
  Widget build(BuildContext context) {
    if (!RemoteControl.on) return widget.child;
    return Shortcuts(
      shortcuts: widget.enabled ? _keys : const {},
      child: Actions(
        actions: {
          DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
            onInvoke: (i) {
              _move(i.direction);
              return null;
            },
          ),
        },
        child: FocusScope(node: _scope, child: widget.child),
      ),
    );
  }
}

/// Marks the button that gets the focus first in a [RemoteButtons] screen.
class RemoteFirst extends StatelessWidget {
  const RemoteFirst({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// The big buttons of a remote menu, in one or more columns.
class RemoteOptionList extends StatelessWidget {
  const RemoteOptionList({
    super.key,
    required this.options,
    this.columns = 1,
    this.width = 320,
  });

  final List<RemoteOption> options;
  final int columns;

  /// The width of one button.
  final double width;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium;
    return SizedBox(
      width: columns * width + (columns - 1) * 10,
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final (i, o) in options.indexed)
            FilledButton.tonal(
              key: Key('remote.option.$i'),
              style: FilledButton.styleFrom(
                fixedSize: Size(width, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: style?.copyWith(fontWeight: FontWeight.w700),
              ),
              onPressed: o.enabled ? o.onPick : null,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (o.icon != null) ...[
                    Icon(o.icon, size: 22),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: Text(
                      o.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens a menu over the game: arrows choose, OK picks (the menu closes first), Back closes it and picks nothing.
/// [atSide] puts it at the right edge, so the board stays in view.
Future<void> showRemoteMenu(
  BuildContext context, {
  required String title,
  required List<RemoteOption> options,
  int columns = 1,
  double width = 320,
  bool atSide = false,
}) async {
  final picked = await showDialog<RemoteOption>(
    context: context,
    barrierColor: atSide ? Colors.black26 : Colors.black54,
    builder: (ctx) => SafeArea(
      minimum: const EdgeInsets.all(24),
      child: Align(
        alignment: atSide ? Alignment.centerRight : Alignment.center,
        child: Material(
          key: const Key('remote.menu'),
          borderRadius: BorderRadius.circular(20),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: RemoteButtons(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 14),
                  RemoteOptionList(
                    columns: columns,
                    width: width,
                    options: [
                      for (final o in options)
                        RemoteOption(
                          o.label,
                          () => Navigator.pop(ctx, o),
                          icon: o.icon,
                          enabled: o.enabled,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  picked?.onPick();
}

/// The pause menu of a game that pauses in a dialog: Resume, [options], Leave. Answers true for Leave. An option runs
/// once the game goes on again.
Future<bool> showRemotePause(
  BuildContext context, {
  List<RemoteOption> options = const [],
}) async {
  var leave = false;
  RemoteOption? picked;
  await showRemoteMenu(
    context,
    title: 'Paused',
    columns: options.length > 3 ? 2 : 1,
    options: [
      RemoteOption('Resume', () {}, icon: Icons.play_arrow_rounded),
      for (final o in options)
        RemoteOption(
          o.label,
          () => picked = o,
          icon: o.icon,
          enabled: o.enabled,
        ),
      RemoteOption(
        'Leave game',
        () => leave = true,
        icon: Icons.logout_rounded,
      ),
    ],
  );
  final run = picked;
  if (run != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) => run.onPick());
    WidgetsBinding.instance.ensureVisualUpdate();
  }
  return leave;
}

/// The pause screen of a game on a TV: Resume first, then what the game offers ([options]), then Leave. Back also
/// resumes (the game's own Escape handling does it).
class RemotePause extends StatelessWidget {
  const RemotePause({
    super.key,
    required this.onResume,
    this.onLeave,
    this.options = const [],
  });

  final VoidCallback onResume;
  final VoidCallback? onLeave;

  /// Extra actions. Picking one resumes the game first.
  final List<RemoteOption> options;

  @override
  Widget build(BuildContext context) {
    final all = [
      RemoteOption('Resume', onResume, icon: Icons.play_arrow_rounded),
      for (final o in options)
        RemoteOption(
          o.label,
          () {
            onResume();
            WidgetsBinding.instance.addPostFrameCallback((_) => o.onPick());
          },
          icon: o.icon,
          enabled: o.enabled,
        ),
      if (onLeave != null)
        RemoteOption('Leave game', onLeave!, icon: Icons.logout_rounded),
    ];
    return RemoteButtons(
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Paused',
                key: const Key('remote.paused'),
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 16),
              RemoteOptionList(options: all, columns: all.length > 5 ? 2 : 1),
            ],
          ),
        ),
      ),
    );
  }
}

/// Play that scrolls on a small window, but on a TV shrinks to fit: a remote moves pieces, it does not scroll. With the
/// remote off it is a plain [SingleChildScrollView].
class ScrollOrFit extends StatelessWidget {
  const ScrollOrFit({super.key, this.padding, this.width, required this.child});

  final EdgeInsetsGeometry? padding;

  /// TV only: lays [child] out this wide, then makes it as large as the screen allows (a small board made for a phone).
  final double? width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!RemoteControl.on) {
      return SingleChildScrollView(padding: padding, child: child);
    }
    return LayoutBuilder(
      builder: (context, box) {
        final fit = FittedBox(
          fit: width == null ? BoxFit.scaleDown : BoxFit.contain,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width ?? box.maxWidth,
            child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
          ),
        );
        return width == null
            ? fit
            : SizedBox.fromSize(size: box.biggest, child: fit);
      },
    );
  }
}
