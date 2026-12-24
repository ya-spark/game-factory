import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:game_core/game_core.dart';

import 'rules/tug_of_war_rules.dart';
import 'tug_head_to_head_screen.dart';
import 'tug_of_war_ids.dart';

/// Tug-of-war quiz: coin-locked (200 coins) in the Craft apps, Game mode only, plays `mcq`
/// items. [harder] is for Champion.
/// [introExtra] is the container's extra on the start screen (this app's "Play with a sibling" button).
MiniGame tugOfWarGameFor({
  bool harder = false,
  Widget? Function(BuildContext context)? introExtra,
}) => MiniGame(
  id: tugOfWarId,
  title: 'Tug of war',
  itemTypes: const {ItemType.mcq},
  minPool: 4,
  modes: const {MiniGameMode.game},
  access: GameAccess.coins,
  coinPrice: tugOfWarCoinPrice,
  build: (ctx) => TugOfWarScreen(
    session: ctx.session,
    onExit: ctx.onExit,
    onAnswered: ctx.onAnswered,
    onScore: ctx.onScore,
    level: levelForSession(ctx.session, harder: harder),
    harder: harder,
    introExtra: introExtra,
    // Head to head: two players race on one keyboard (docs/SPEC.md); needs a window 600 dp wide.
    offerHeadToHead: true,
  ),
);

final MiniGame tugOfWarGame = tugOfWarGameFor();

class TugOfWarScreen extends StatefulWidget {
  const TugOfWarScreen({
    super.key,
    required this.session,
    required this.onExit,
    required this.level,
    this.onAnswered,
    this.onScore,
    this.random,
    this.harder = false,
    this.introExtra,
    this.offerHeadToHead = false,
  });
  final QuizSession session;

  /// Adds the Head to head button to the start screen (windows 600 dp and wider).
  final bool offerHeadToHead;
  final VoidCallback onExit;
  final MiniGameLevel level;
  final void Function(AnswerResult, QuizSession)? onAnswered;
  final void Function(int)? onScore;
  final Random? random;

  /// Champion: the harder setting (also used for family games).
  final bool harder;

  /// The container's extra on the start screen (a sibling game button), or null.
  final Widget? Function(BuildContext context)? introExtra;

  @override
  State<TugOfWarScreen> createState() => _TugOfWarScreenState();
}

class _TugOfWarScreenState extends State<TugOfWarScreen> {
  late final TugOfWarRun _run = TugOfWarRun(widget.level);
  bool _head = false;

  bool _showHead(BuildContext context) =>
      widget.offerHeadToHead &&
      !RemoteControl.on &&
      WindowClass.ofContext(context) != WindowClass.compact;

  /// The start screen's extras: Head to head (this package) and the container's sibling button.
  Widget? _extras(BuildContext context) {
    // One player on a TV: no head to head, no sibling game.
    if (RemoteControl.on) return null;
    final sibling = widget.introExtra?.call(context);
    final head = _showHead(context)
        ? OutlinedButton(
            key: TugIds.modeHeadToHead,
            onPressed: () => setState(() => _head = true),
            child: Text(withKey('Head to head (2 players)', 'H')),
          )
        : null;
    if (sibling == null && head == null) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [?head, ?sibling],
    );
  }

  void _answered(AnswerResult r, QuizSession s) {
    // Younger: the child keeps trying until right, so the rope only ever moves their way.
    setState(() => _run.answer(correct: widget.level.older ? r.correct : true));
    widget.onAnswered?.call(r, s);
  }

  @override
  Widget build(BuildContext context) {
    if (_head) {
      return TugOfWarHeadToHeadScreen(
        items: widget.session.items,
        level: widget.level,
        onExit: widget.onExit,
        random: widget.random,
      );
    }
    final st = _run.settings;
    final older = widget.level.older;
    return ChoiceGameScreen(
      gameId: tugOfWarId,
      title: 'Tug of war',
      howTo: older
          ? 'Answer right to pull the rope to your side. A wrong or slow answer lets it slip back. '
                'Get it to your end to win a round.'
          : 'Answer right to pull the rope to your side. If it is not that one, try another.',
      session: widget.session,
      level: widget.level,
      secondsPerQuestion: st.secondsPerQuestion,
      retry: !older,
      random: widget.random,
      onExit: widget.onExit,
      onAnswered: _answered,
      onScore: (score) => widget.onScore?.call(score),
      layout: (p, r) {
        final o = layoutTugOptions(p.item, st.options, r);
        return o == null
            ? null
            : [for (final x in o) ChoiceOption(x.label, x.correct)];
      },
      fieldBuilder: (context, f) => _TugField(field: f, run: _run),
      introExtra: _extras(context),
      introShortcuts: _showHead(context)
          ? {LogicalKeyboardKey.keyH: () => setState(() => _head = true)}
          : const {},
      introHints: _showHead(context) ? const [('H', 'head to head')] : const [],
    );
  }
}

class _TugField extends StatelessWidget {
  const _TugField({required this.field, required this.run});
  final ChoiceField field;
  final TugOfWarRun run;

  String get _status {
    final reach = run.settings.reach;
    final p = run.position;
    final where = p == 0
        ? 'in the middle'
        : p > 0
        ? '$p of $reach steps toward you'
        : '${-p} of $reach steps toward the quiz';
    return 'Rope $where. Rounds won ${run.roundsWon}, lost ${run.roundsLost}.';
  }

  @override
  Widget build(BuildContext context) {
    final pal = MiniGamePalette(context);
    final theme = Theme.of(context);
    final f = field;
    final end = run.lastEnd;
    return ScrollOrFit(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Semantics(
            container: true,
            label: _status,
            child: ExcludeSemantics(
              child: SizedBox(
                key: GameIds.mgRope(f.gameId),
                height: 104,
                width: double.infinity,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: run.position.toDouble()),
                  duration: reduceMotionOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 450),
                  curve: Curves.easeOutBack,
                  builder: (_, pos, _) => CustomPaint(
                    painter: TugRopePainter(
                      position: pos,
                      reach: run.settings.reach,
                      me: JuiceColors.sky,
                      them: const Color(0xFFF2994A),
                      rope: JuiceColors.gold,
                      marker: JuiceColors.good,
                      edge: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          JuiceChip(
            child: Text(
              'Won ${run.roundsWon}  ·  Lost ${run.roundsLost}',
              style: juiceChipStyle(context),
            ),
          ),
          if (end != TugRoundEnd.none && f.answered)
            Semantics(
              liveRegion: true,
              child: Text(
                end == TugRoundEnd.won
                    ? 'You pulled it all the way. Round won!'
                    : 'The rope slipped to the other end. New round!',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: JuiceColors.yellow,
                  fontWeight: FontWeight.w800,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 8),
          for (var i = 0; i < f.options.length; i++) _option(context, pal, i),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, MiniGamePalette pal, int i) {
    final f = field;
    final o = f.options[i];
    final off = f.disabled.contains(i);
    final shownRight = f.revealed && o.correct;
    final (fill, fg) = off
        ? (const Color(0x33FFFFFF), Colors.white54)
        : shownRight
        ? (JuiceColors.good, JuiceColors.night)
        : (JuiceColors.gold, JuiceColors.night);
    final status = off
        ? 'not this one'
        : shownRight
        ? 'the right answer'
        : '';
    final enabled = !off && !f.answered;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        excludeSemantics: true,
        enabled: enabled,
        label: status.isEmpty ? o.label : '${o.label}, $status',
        onTap: enabled ? () => f.onPick(i) : null,
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: shownRight ? Colors.white : JuiceColors.goldDark,
              width: shownRight ? 3 : 2,
            ),
          ),
          child: RemoteFirst(
            child: InkWell(
              key: GameIds.mgChoice(f.gameId, i),
              borderRadius: BorderRadius.circular(12),
              onTap: enabled ? () => f.onPick(i) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Center(
                    child: ChoiceLabel(
                      index: i,
                      child: Text(
                        o.label,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: fg, fontWeight: FontWeight.bold),
                      ),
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

/// Two toy robots at the ends, a braided rope between them and a flag on it. Shapes only, no people or animals.
/// The robot on the side that is losing the pull looks worried; the other one smiles.
class TugRopePainter extends CustomPainter {
  TugRopePainter({
    required this.position,
    required this.reach,
    required this.me,
    required this.them,
    required this.rope,
    required this.marker,
    required this.edge,
  });
  final num position;
  final int reach;
  final Color me;
  final Color them;
  final Color rope;
  final Color marker;
  final Color edge;

  void _robot(Canvas c, Offset center, double s, Color color, int mood) {
    final p = Paint()..isAntiAlias = true;
    final dark = Color.lerp(color, Colors.black, 0.25)!;
    final head = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: s, height: s * 0.9),
      Radius.circular(s * 0.25),
    );
    // antenna
    c.drawLine(
      center.translate(0, -s * 0.45),
      center.translate(0, -s * 0.72),
      Paint()
        ..color = dark
        ..strokeWidth = s * 0.07
        ..strokeCap = StrokeCap.round,
    );
    c.drawCircle(
      center.translate(0, -s * 0.76),
      s * 0.1,
      p..color = const Color(0xFFFFD23F),
    );
    c.drawRRect(head.shift(Offset(0, s * 0.06)), p..color = dark);
    c.drawRRect(head, p..color = color);
    // face plate
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center.translate(0, s * 0.02),
          width: s * 0.74,
          height: s * 0.5,
        ),
        Radius.circular(s * 0.16),
      ),
      p..color = const Color(0xFF14213D),
    );
    final eye = Paint()
      ..color = Colors.white
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final dx in [-0.17, 0.17]) {
      if (mood > 0) {
        c.drawArc(
          Rect.fromCenter(
            center: center.translate(s * dx, -s * 0.02),
            width: s * 0.17,
            height: s * 0.14,
          ),
          3.14159,
          3.14159,
          false,
          eye,
        );
      } else {
        c.drawCircle(
          center.translate(s * dx, -s * 0.03),
          s * (mood < 0 ? 0.075 : 0.06),
          p..color = Colors.white,
        );
      }
    }
    if (mood > 0) {
      c.drawArc(
        Rect.fromCenter(
          center: center.translate(0, s * 0.1),
          width: s * 0.3,
          height: s * 0.16,
        ),
        0,
        3.14159,
        false,
        eye..color = const Color(0xFFFFD23F),
      );
    } else if (mood < 0) {
      c.drawArc(
        Rect.fromCenter(
          center: center.translate(0, s * 0.2),
          width: s * 0.26,
          height: s * 0.12,
        ),
        3.14159,
        3.14159,
        false,
        eye..color = const Color(0xFFFF6B6B),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * 0.55;
    final end = size.height * 0.42;
    final left = end * 2.1;
    final right = size.width - end * 2.1;
    // ground
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        y + end * 0.9,
        size.width,
        y + end * 1.15,
        const Radius.circular(4),
      ),
      Paint()..color = edge.withValues(alpha: 0.35),
    );
    // braided rope: a thick line with short slanted marks
    canvas.drawLine(
      Offset(left, y),
      Offset(right, y),
      Paint()
        ..color = rope
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    final braid = Paint()
      ..color = edge.withValues(alpha: 0.55)
      ..strokeWidth = 2;
    for (var x = left + 6; x < right - 6; x += 9) {
      canvas.drawLine(Offset(x, y - 3.5), Offset(x + 4, y + 3.5), braid);
    }
    // step ticks under the rope, the middle one taller
    for (var k = -reach; k <= reach; k++) {
      final x = left + (right - left) * (k + reach) / (2 * reach);
      canvas.drawLine(
        Offset(x, y + 10),
        Offset(x, y + (k == 0 ? 24 : 17)),
        Paint()
          ..color = edge
          ..strokeWidth = 2,
      );
    }
    // robots: the quiz on the left, the child on the right
    final lead = position.toDouble();
    _robot(
      canvas,
      Offset(end, y - end * 0.1),
      end * 1.5,
      them,
      lead > 0 ? -1 : (lead < 0 ? 1 : 0),
    );
    _robot(
      canvas,
      Offset(size.width - end, y - end * 0.1),
      end * 1.5,
      me,
      lead > 0 ? 1 : (lead < 0 ? -1 : 0),
    );
    // the flag on a pole
    final mx = left + (right - left) * (position + reach) / (2 * reach);
    canvas.drawLine(
      Offset(mx, y),
      Offset(mx, y - 30),
      Paint()
        ..color = edge
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(mx, y - 30)
        ..lineTo(mx + (lead >= 0 ? 20 : -20), y - 23)
        ..lineTo(mx, y - 16)
        ..close(),
      Paint()..color = marker,
    );
    canvas.drawCircle(Offset(mx, y), 8, Paint()..color = marker);
    canvas.drawCircle(
      Offset(mx, y),
      8,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(TugRopePainter o) =>
      o.position != position ||
      o.reach != reach ||
      o.me != me ||
      o.them != them;
}
