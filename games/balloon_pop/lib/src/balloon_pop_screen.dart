import 'dart:math';

import 'package:flutter/material.dart';

import 'package:game_core/game_core.dart';

import 'rules/balloon_pop_rules.dart';

/// Balloon pop: free, Game mode only, plays multiple-choice and numeric items.
/// [harder] is for Champion (older level, tighter settings).
MiniGame balloonPopGameFor({bool harder = false}) => MiniGame(
  id: balloonPopId,
  title: 'Balloon pop',
  itemTypes: const {ItemType.mcq, ItemType.numeric},
  sizes: SizeAccept.shortOnly,
  minPool: 4,
  modes: const {MiniGameMode.game},
  build: (ctx) => BalloonPopScreen(
    session: ctx.session,
    onExit: ctx.onExit,
    onAnswered: ctx.onAnswered,
    onScore: ctx.onScore,
    level: levelForSession(ctx.session, harder: harder),
  ),
);

final MiniGame balloonPopGame = balloonPopGameFor();

class BalloonPopScreen extends StatelessWidget {
  const BalloonPopScreen({
    super.key,
    required this.session,
    required this.onExit,
    required this.level,
    this.onAnswered,
    this.onScore,
    this.random,
  });
  final QuizSession session;
  final VoidCallback onExit;
  final MiniGameLevel level;
  final void Function(AnswerResult, QuizSession)? onAnswered;
  final void Function(int)? onScore;
  final Random? random;

  @override
  Widget build(BuildContext context) {
    final st = BalloonPopSettings.forLevel(level);
    return ChoiceGameScreen(
      gameId: balloonPopId,
      title: 'Balloon pop',
      howTo: level.older
          ? 'Pop the balloon with the right answer before time runs out.'
          : 'Pop the balloon with the right answer. If it is not that one, try another.',
      session: session,
      level: level,
      secondsPerQuestion: st.secondsPerQuestion,
      retry: !level.older,
      random: random,
      onExit: onExit,
      onAnswered: onAnswered,
      onScore: onScore,
      layout: (p, r) {
        final b = layoutBalloons(p.item, st.balloons, r);
        return b == null
            ? null
            : [for (final x in b) ChoiceOption(x.label, x.correct)];
      },
      fieldBuilder: (context, f) =>
          _BalloonField(field: f, riseSeconds: st.riseSeconds, large: st.large),
    );
  }
}

class _BalloonField extends StatefulWidget {
  const _BalloonField({
    required this.field,
    required this.riseSeconds,
    required this.large,
  });
  final ChoiceField field;
  final double riseSeconds;
  final bool large;

  @override
  State<_BalloonField> createState() => _BalloonFieldState();
}

class _BalloonFieldState extends State<_BalloonField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rise = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (widget.riseSeconds * 1000).round()),
  );
  bool _running = false;

  @override
  void dispose() {
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;
    // Balloons float while a question is open; with reduced motion, or once answered, they rest.
    final move = !f.reduceMotion && !f.answered;
    if (move && !_running) {
      _running = true;
      _rise.repeat();
    } else if (!move && _running) {
      _running = false;
      _rise.stop();
    }
    final pal = MiniGamePalette(context);
    final theme = Theme.of(context);
    final n = f.options.length;
    return LayoutBuilder(
      builder: (context, box) {
        final base = widget.large ? 104.0 : 80.0;
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final d = min(base * max(1.0, scale * 0.85), box.maxWidth / n * 1.4);
        final h = d * 1.25;
        final travel = max(0.0, box.maxHeight - h);
        return AnimatedBuilder(
          animation: _rise,
          builder: (_, _) {
            final t = move ? _rise.value : 0.5;
            return Stack(
              children: [
                for (var i = 0; i < n; i++)
                  _balloon(pal, theme, f, i, n, d, h, travel, t, box.maxWidth),
              ],
            );
          },
        );
      },
    );
  }

  Widget _balloon(
    MiniGamePalette pal,
    ThemeData theme,
    ChoiceField f,
    int i,
    int n,
    double d,
    double h,
    double travel,
    double t,
    double width,
  ) {
    final o = f.options[i];
    final off = f.disabled.contains(i);
    final shownRight = f.revealed && o.correct;
    final popped = f.answered && !o.correct;
    // Resting balloons sit at staggered heights.
    final height = f.reduceMotion || f.answered
        ? (i.isEven ? 0.3 : 0.6)
        : balloonHeight(i, n, t);
    // Sprite by state: grey once popped wrong, green for the right one, else cycle the colours.
    const cycle = ['red', 'blue', 'yellow', 'purple', 'orange'];
    final colour = off
        ? 'grey'
        : shownRight
        ? 'green'
        : cycle[i % cycle.length];
    final fg = (colour == 'red' || colour == 'blue' || colour == 'purple')
        ? Colors.white
        : _ink;
    final left = (balloonLane(i, n) * width - d / 2)
        .clamp(0.0, max(0.0, width - d))
        .toDouble();
    final status = off
        ? 'popped, not this one'
        : shownRight
        ? 'the right balloon'
        : popped
        ? 'floated away'
        : '';
    return Positioned(
      left: left,
      bottom: travel * height,
      width: d,
      height: h,
      child: Semantics(
        button: true,
        excludeSemantics: true,
        enabled: !off && !f.answered,
        label: status.isEmpty ? o.label : '${o.label}, $status',
        onTap: off || f.answered ? null : () => f.onPick(i),
        child: _remoteTarget(
          enabled: !off && !f.answered,
          onPick: () => f.onPick(i),
          child: GestureDetector(
            key: GameIds.mgChoice(f.gameId, i),
            behavior: HitTestBehavior.opaque,
            onTap: off || f.answered ? null : () => f.onPick(i),
            child: Opacity(
              opacity: popped ? 0.35 : 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/balloon_$colour.png',
                    package: 'game_balloon_pop',
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    excludeFromSemantics: true,
                  ),
                  Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: h * 0.12),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (i < 4 && !RemoteControl.on)
                              Text(
                                '${i + 1}',
                                key: Key('balloon_pop.key.$i'),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: fg.withValues(alpha: 0.8),
                                ),
                              ),
                            Text(
                              o.label,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: fg,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// TV remote: the balloon can take the focus, and OK pops it.
  Widget _remoteTarget({
    required bool enabled,
    required VoidCallback onPick,
    required Widget child,
  }) {
    if (!RemoteControl.on) return child;
    return RemoteFirst(
      child: FocusableActionDetector(
        enabled: enabled,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onPick();
              return null;
            },
          ),
        },
        child: child,
      ),
    );
  }
}

const _ink = Color(0xFF2D2A4A);
