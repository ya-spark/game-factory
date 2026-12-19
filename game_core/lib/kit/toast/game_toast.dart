/// A small message over a game that hides by itself and never blocks play (owner, 19 Dec 2026): the struggle ladder
/// says "Let's try a bit easier" through it. One widget for every game and container (SH1).
library;

import 'dart:async';

import 'package:flutter/material.dart';

/// Stable test ids of the toast (hard rule 4).
abstract final class GameToastIds {
  static const toast = Key('game.toast');
  static const text = Key('game.toast.text');
  static const action = Key('game.toast.action');
  static const close = Key('game.toast.close');
}

/// What a toast says. [id] is unique per message so a new one replaces the old.
class GameToastMessage {
  const GameToastMessage(
    this.id,
    this.text, {
    this.actionLabel,
    this.onAction,
    this.duration = const Duration(seconds: 6),
  });
  final int id;
  final String text;

  /// An optional button ("Go to easy"). Offered, never forced: the toast hides by itself if it is ignored.
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
}

/// Draws [message] near the bottom (or, with [top], the top) centre of the area it sits in and hides it after its
/// duration. A plain toast takes no touches at all (they pass through to the game below it); a toast with a button takes
/// touches on its own pill only. Put it in a [Stack] over the game.
class GameToastLayer extends StatefulWidget {
  const GameToastLayer({
    super.key,
    required this.message,
    required this.onHidden,
    this.bottom = 84,
    this.top,
  });

  /// The toast to show, or null for none.
  final GameToastMessage? message;

  /// The toast hid (time ran out or the close button): the container drops the message.
  final void Function(int id) onHidden;

  /// Distance from the bottom edge of the layer (used when [top] is null).
  final double bottom;

  /// Distance from the top edge: the toast sits at the top instead of the bottom (a game whose lower area holds
  /// buttons, such as Door runner's wrong-answer pop-up).
  final double? top;

  @override
  State<GameToastLayer> createState() => _GameToastLayerState();
}

class _GameToastLayerState extends State<GameToastLayer> {
  Timer? _timer;
  int? _armedFor;

  @override
  void didUpdateWidget(GameToastLayer old) {
    super.didUpdateWidget(old);
    _arm();
  }

  @override
  void initState() {
    super.initState();
    _arm();
  }

  void _arm() {
    final m = widget.message;
    if (m == null) {
      _timer?.cancel();
      _armedFor = null;
      return;
    }
    if (_armedFor == m.id) return;
    _armedFor = m.id;
    _timer?.cancel();
    _timer = Timer(m.duration, () {
      if (mounted && _armedFor == m.id) widget.onHidden(m.id);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    if (m == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Positioned(
      left: 12,
      right: 12,
      top: widget.top,
      bottom: widget.top == null ? widget.bottom : null,
      child: Align(
        alignment: widget.top == null
            ? Alignment.bottomCenter
            : Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TweenAnimationBuilder<double>(
            key: ValueKey('toast.${m.id}'),
            tween: Tween(begin: reduce ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 220),
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, (1 - t) * 12),
                child: child,
              ),
            ),
            child: Semantics(
              liveRegion: true,
              container: true,
              child: IgnorePointer(
                ignoring: m.actionLabel == null,
                child: Material(
                  key: GameToastIds.toast,
                  color: const Color(0xF2201A4D),
                  elevation: 6,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: const BorderSide(
                      color: Color(0xFFB9A8FF),
                      width: 1.2,
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      m.actionLabel == null ? 16 : 6,
                      6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            m.text,
                            key: GameToastIds.text,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (m.actionLabel != null) ...[
                          const SizedBox(width: 8),
                          TextButton(
                            key: GameToastIds.action,
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFFFD66B),
                              minimumSize: const Size(48, 40),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            onPressed: () {
                              widget.onHidden(m.id);
                              m.onAction?.call();
                            },
                            child: Text(
                              m.actionLabel!,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                        if (m.actionLabel != null)
                          IconButton(
                            key: GameToastIds.close,
                            tooltip: 'Close',
                            iconSize: 18,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            color: Colors.white70,
                            onPressed: () => widget.onHidden(m.id),
                            icon: const Icon(Icons.close),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
