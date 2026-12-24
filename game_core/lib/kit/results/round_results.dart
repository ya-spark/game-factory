import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'celebrate.dart';
import 'result_ids.dart';
import '../keys/key_labels.dart';
import 'next_topic_card.dart';
import 'round_flow.dart';

/// The shared results screen of the web (B-20 point 5): 1 to 3 stars, the score, a streak line, one big "Next game"
/// button and "Play again". Every game draws it through here, so the screen is the same everywhere.
///
/// Keys (printed on the buttons): Enter or Space is Next game (or Play again when no next game is known), R is Play
/// again, Esc is Done (the game's own Esc handling leaves). The primary button takes the focus, as the Start button does,
/// so the keys work without a click. The first half second ignores the buttons: an Enter still held from the last
/// answer must not skip the results.
///
/// Only call it when [RoundFlowScope.maybeOf] is not null; the apps keep their own results.
class RoundResults extends StatefulWidget {
  const RoundResults({
    super.key,
    required this.gameId,
    required this.stars,
    required this.onDone,
    this.score,
    this.headline,
    this.detail,
    this.roundStreak,
    this.onAgain,
    this.starsMax = 3,
    this.correct,
    this.total,
    this.extra,
    this.framed = true,
    this.arcade = false,
    this.lastAnswers,
    this.bestBefore,
  });

  /// The game-like look (owner, 19 Dec 2026): a short animated reveal (the panel and stars bounce in with a burst, the
  /// score counts up), a "N of last 10" summary, the best so far, a line that pulls the player back, a strong "Play
  /// again" first and the same next-topic card with its countdown. Reduced motion shows the final state at once. Off
  /// by default: only a game that asks gets it.
  final bool arcade;

  /// Arcade: the last answers of the run, oldest first (true = right), for the ten dots and "N of last 10".
  final List<bool>? lastAnswers;

  /// Arcade: the best score before this round (the container's best), for "New best!" and "Best N". Null or 0: none.
  final int? bestBefore;

  /// The game's id (the stars are kept under it).
  final String gameId;

  /// 1 to [starsMax] (a finished round earns at least one).
  final int stars;
  final int starsMax;
  final int? score;

  /// One short line on top ("Round finished", "New best!").
  final String? headline;

  /// A line under the score ("7 of 10 right").
  final String? detail;

  /// Right answers and answers given in the round (shown by the game itself). The next-topic proposal does not
  /// depend on them: the container decides from the pass rule over all answers ([RoundFlow.proposal]).
  final int? correct;
  final int? total;

  /// The longest run of right answers (shown when 2 or more).
  final int? roundStreak;

  /// Starts another round inside the game. Null: the container restarts the game ([RoundFlow.playAgain]).
  final VoidCallback? onAgain;

  /// Leaves the results (Done, Esc).
  final VoidCallback onDone;

  /// Something small under the buttons (a hint, a leaderboard link).
  final Widget? extra;

  /// False when the game already draws a card around the results: no card of its own then.
  final bool framed;

  @override
  State<RoundResults> createState() => _RoundResultsState();
}

class _RoundResultsState extends State<RoundResults>
    with SingleTickerProviderStateMixin {
  String? _dayStreak;
  bool _armed = false;
  Timer? _arm;
  RoundFlow? _flow;
  final FocusNode _primary = FocusNode(debugLabel: 'results.primary');

  /// The arcade reveal: 0 to 1 over 2.2 seconds, once. Everything in it (bounce-ins, the count-up, the pulse of the
  /// big button) is a window of this one value, so nothing repeats and a test can settle.
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  bool _revealStarted = false;

  @override
  void initState() {
    super.initState();
    _arm = Timer(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _armed = true);
    });
    // The game's key listener holds the focus: take it, so Enter and Space press the big button and R reaches us.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _primary.requestFocus();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_revealStarted && widget.arcade) {
      _revealStarted = true;
      if (celebrateReduced(context)) {
        _reveal.value = 1;
      } else {
        _reveal.forward();
      }
    }
    final flow = RoundFlowScope.maybeOf(context);
    if (_flow == null && flow != null) {
      _flow = flow;
      // Keep the result once, after the first frame (the flow may set state of the page around).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final line = flow.recordRound(
          gameId: widget.gameId,
          stars: widget.stars.clamp(1, widget.starsMax),
          score: widget.score,
        );
        if (line != null) setState(() => _dayStreak = line);
        if (flow.proposal != null) flow.proposalShown();
      });
    }
  }

  @override
  void dispose() {
    _flow?.resultsClosed();
    _arm?.cancel();
    _reveal.dispose();
    _primary.dispose();
    super.dispose();
  }

  final GlobalKey _cardKey = GlobalKey(debugLabel: 'nextTopicCard');

  void _guard(VoidCallback f) {
    if (_armed) f();
  }

  @override
  Widget build(BuildContext context) {
    final flow = _flow ?? RoundFlowScope.maybeOf(context);
    if (flow == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: flow,
      builder: (context, _) => _body(context, flow),
    );
  }

  Widget _body(BuildContext context, RoundFlow flow) {
    if (widget.arcade) return _arcade(context, flow);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // A difficulty passed in this round: ONE next-topic card with a countdown replaces the "Next game" button.
    final up = flow.proposal;
    final next = up == null ? flow.nextGameTitle : null;
    final again = widget.onAgain ?? (flow.canPlayAgain ? flow.playAgain : null);
    final stars = widget.stars.clamp(1, widget.starsMax);
    final streak = (widget.roundStreak ?? 0) >= 2
        ? 'Best streak: ${widget.roundStreak} right in a row'
        : _dayStreak;
    final againIsPrimary = next == null && up == null && again != null;
    return LayoutBuilder(
      builder: (context, box) {
        final short = box.maxHeight < 380;
        final starSize = short ? 34.0 : 52.0;
        final gap = short ? 6.0 : 12.0;
        final nextButton = next == null
            ? null
            : FilledButton(
                key: RoundResultIds.next,
                focusNode: _primary,
                style: FilledButton.styleFrom(
                  minimumSize: Size(short ? 220 : 260, short ? 48 : 60),
                  textStyle: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: () => _guard(flow.playNext),
                child: Text(
                  hintedLabel(context, 'Next game: $next', 'Enter'),
                  textAlign: TextAlign.center,
                ),
              );
        final againButton = again == null
            ? null
            : (againIsPrimary
                  ? FilledButton(
                      key: RoundResultIds.again,
                      autofocus: true,
                      style: FilledButton.styleFrom(
                        minimumSize: Size(short ? 220 : 260, short ? 48 : 60),
                      ),
                      onPressed: () => _guard(again),
                      child: Text(hintedLabel(context, 'Play again', 'Enter')),
                    )
                  : OutlinedButton(
                      key: RoundResultIds.again,
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size(0, short ? 44 : 48),
                      ),
                      onPressed: () => _guard(again),
                      child: Text(hintedLabel(context, 'Play again', 'R')),
                    ));
        final doneButton = TextButton(
          key: RoundResultIds.done,
          style: TextButton.styleFrom(minimumSize: Size(0, short ? 44 : 48)),
          onPressed: widget.onDone,
          child: Text(hintedLabel(context, 'Done', 'Esc')),
        );
        final buttons = <Widget>[?nextButton, ?againButton, doneButton];
        final card = up == null
            ? null
            : NextTopicCard(
                // The same State when the window turns (the card moves between the two layouts): the countdown is
                // neither restarted nor lost.
                key: _cardKey,
                proposal: up,
                framed: false,
                onGo: flow.proposalGo,
                onStop: flow.proposalStop,
                closeLabel: 'Stay here',
              );
        final header = Semantics(
          container: true,
          liveRegion: true,
          label:
              '${widget.headline ?? 'Round finished'}. $stars of ${widget.starsMax} stars.'
              '${widget.score == null ? '' : ' Score ${widget.score}.'}${widget.detail == null ? '' : ' ${widget.detail}.'}',
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.headline ?? 'Round finished',
                  style:
                      (short
                              ? theme.textTheme.titleLarge
                              : theme.textTheme.headlineSmall)
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: gap),
                Row(
                  key: RoundResultIds.stars,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < widget.starsMax; i++)
                      Icon(
                        i < stars
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: starSize,
                        color: i < stars
                            ? const Color(0xFFFFB300)
                            : scheme.outline,
                      ),
                  ],
                ),
                if (widget.score != null) ...[
                  SizedBox(height: gap / 2),
                  Text(
                    'Score ${widget.score}',
                    key: RoundResultIds.score,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ],
                if (widget.detail != null)
                  Text(
                    widget.detail!,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurface,
                    ),
                    textAlign: TextAlign.center,
                  ),
                if (streak != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      streak,
                      key: RoundResultIds.streak,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
        );
        final cardArea = <Widget>[
          if (card != null) ...[card, SizedBox(height: gap)],
          if (short)
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: buttons,
            )
          else
            for (var i = 0; i < buttons.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              buttons[i],
            ],
          if (widget.extra != null) ...[SizedBox(height: gap), widget.extra!],
        ];
        // A short, wide window (a phone on its side): the result on the left, the proposal and the buttons on the
        // right, so nothing is cut off and the page does not scroll.
        final sideBySide = short && box.maxWidth >= 600;
        final Widget content = sideBySide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: header),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: cardArea,
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  header,
                  SizedBox(height: gap * 1.5),
                  ...cardArea,
                ],
              );
        return Focus(
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            if (event.logicalKey == LogicalKeyboardKey.keyR &&
                (next != null || up != null) &&
                again != null) {
              _guard(again);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(short ? 8 : 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: sideBySide ? 820 : 460),
                child: Material(
                  key: RoundResultIds.panel,
                  color: widget.framed ? scheme.surface : Colors.transparent,
                  elevation: widget.framed ? 2 : 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: short ? 10 : 20,
                    ),
                    child: content,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ---- the game-like (arcade) results ---------------------------------------------------------------------------

  static const _ink = Color(0xFF1B1446);
  static const _lilac = Color(0xFFB896FF);
  static const _gold = Color(0xFFFFC740);
  static const _mint = Color(0xFF3DDC97);
  static const _pink = Color(0xFFFF6B8A);

  Widget _arcade(BuildContext context, RoundFlow flow) {
    final theme = Theme.of(context);
    final up = flow.proposal;
    final next = up == null ? flow.nextGameTitle : null;
    final again = widget.onAgain ?? (flow.canPlayAgain ? flow.playAgain : null);
    final stars = widget.stars.clamp(1, widget.starsMax);
    final score = widget.score ?? 0;
    final bestBefore = widget.bestBefore ?? 0;
    final newBest = score > 0 && score > bestBefore;
    final best = max(bestBefore, score);
    final streakN = widget.roundStreak ?? 0;
    final last = widget.lastAnswers ?? const <bool>[];
    final rightOfLast = last.where((e) => e).length;
    final line = ResultsLines.pick(
      newBest: newBest,
      streak: streakN,
      stars: stars,
      seed: score + (widget.total ?? 0) + stars,
    );
    final againPrimary = up == null && again != null;
    return LayoutBuilder(
      builder: (context, box) {
        final short = box.maxHeight < 380;
        final sideBySide = short && box.maxWidth >= 600;
        // A phone upright with the next-topic card: everything is a little smaller so the buttons stay on screen.
        final compact = !short && up != null && box.maxHeight < 800;
        final tight = short || compact;
        final gap = short ? 6.0 : (compact ? 6.0 : 12.0);
        final starSize = short ? 34.0 : (compact ? 38.0 : 50.0);
        final burstSize = short ? 120.0 : 200.0;
        final scoreSize = short ? 30.0 : (compact ? 34.0 : 44.0);
        final headline = widget.headline ?? 'Round finished';

        Widget text(
          String t, {
          double size = 16,
          FontWeight w = FontWeight.w600,
          Color c = Colors.white,
          Key? key,
        }) => Text(
          t,
          key: key,
          textAlign: TextAlign.center,
          style: TextStyle(color: c, fontSize: size, fontWeight: w),
        );

        // The stars bounce in one after another, with a burst of sparkles behind them.
        final starBurst = CelebrationBurst(
          size: burstSize,
          delay: 0.12,
          child: Row(
            key: RoundResultIds.stars,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.starsMax; i++)
                i < stars
                    ? BounceIn(
                        parent: _reveal,
                        begin: 0.1 + 0.12 * i,
                        end: 0.45 + 0.12 * i,
                        child: Icon(
                          Icons.star_rounded,
                          size: starSize,
                          color: _gold,
                        ),
                      )
                    : Icon(
                        Icons.star_outline_rounded,
                        size: starSize,
                        color: Colors.white38,
                      ),
            ],
          ),
        );

        // The burst paints beyond the stars' own box: no extra height in the layout.
        final starRow = SizedBox(
          height: starSize + 8,
          child: OverflowBox(
            maxHeight: burstSize,
            maxWidth: burstSize + 60,
            child: starBurst,
          ),
        );

        // The score counts up; a coin pops when it lands.
        final scoreRow = AnimatedBuilder(
          animation: _reveal,
          builder: (context, _) {
            final f = Curves.easeOutCubic.transform(
              ((_reveal.value - 0.2) / 0.55).clamp(0.0, 1.0),
            );
            final shown = (score * f).round();
            return Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Score ',
                        style: TextStyle(
                          fontSize: scoreSize * 0.45,
                          fontWeight: FontWeight.w700,
                          color: _lilac,
                        ),
                      ),
                      TextSpan(
                        text: '$shown',
                        style: TextStyle(
                          fontSize: scoreSize,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          shadows: const [Shadow(color: _gold, blurRadius: 14)],
                        ),
                      ),
                    ],
                  ),
                  key: RoundResultIds.score,
                ),
                if (score > 0) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: scoreSize * 0.8,
                    height: scoreSize * 1.2,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: CoinPop(
                        t: CurvedAnimation(
                          parent: _reveal,
                          curve: const Interval(0.7, 1.0),
                        ),
                        size: scoreSize * 0.6,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        );

        Widget chip(Widget child, {Color? border, Color? fill}) => DecoratedBox(
          decoration: BoxDecoration(
            color: fill ?? Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border ?? Colors.white24),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: tight ? 3 : 6,
            ),
            child: child,
          ),
        );

        // New best (a badge that pulses while the reveal runs) or the best so far.
        final bestChip = newBest
            ? AnimatedBuilder(
                animation: _reveal,
                builder: (context, _) {
                  final pulse = _reveal.isCompleted
                      ? 1.0
                      : 1 + 0.07 * sin(_reveal.value * 5 * 2 * pi).abs();
                  return Transform.scale(
                    scale: pulse,
                    child: chip(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.emoji_events_rounded,
                            size: 18,
                            color: _ink,
                          ),
                          const SizedBox(width: 6),
                          text(
                            'New best!',
                            size: 15,
                            w: FontWeight.w900,
                            c: _ink,
                          ),
                        ],
                      ),
                      fill: _gold,
                      border: Colors.white,
                    ),
                  );
                },
              )
            : (best > 0
                  ? chip(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.flag_rounded,
                            size: 16,
                            color: _lilac,
                          ),
                          const SizedBox(width: 6),
                          text('Best $best', size: 14, w: FontWeight.w700),
                        ],
                      ),
                    )
                  : null);

        final lastTen = last.isEmpty
            ? null
            : chip(
                Row(
                  key: RoundResultIds.lastTen,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 10; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < last.length
                                ? (last[i] ? _mint : _pink)
                                : Colors.transparent,
                            border: Border.all(color: Colors.white38, width: 1),
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    text(
                      '$rightOfLast of last ${last.length}',
                      size: 14,
                      w: FontWeight.w700,
                    ),
                  ],
                ),
              );
        final streakText = streakN >= 2
            ? 'Best streak $streakN in a row'
            : _dayStreak;
        final streakChip = streakText == null
            ? null
            : chip(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (streakN >= 2)
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 18,
                        color: Color(0xFFFF8A3D),
                      ),
                    if (streakN >= 2) const SizedBox(width: 4),
                    Flexible(
                      child: text(
                        streakText,
                        size: 14,
                        w: FontWeight.w700,
                        key: RoundResultIds.streak,
                      ),
                    ),
                  ],
                ),
              );

        final header = Semantics(
          container: true,
          liveRegion: true,
          label:
              '$headline. $stars of ${widget.starsMax} stars. Score $score.'
              '${widget.detail == null ? '' : ' ${widget.detail}.'}'
              '${newBest
                  ? ' New best.'
                  : best > 0
                  ? ' Best $best.'
                  : ''}',
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BounceIn(
                  parent: _reveal,
                  end: 0.35,
                  child: text(
                    headline,
                    size: short ? 24 : (compact ? 26 : 32),
                    w: FontWeight.w900,
                  ),
                ),
                SizedBox(height: gap / 2),
                starRow,
                SizedBox(height: gap / 2),
                scoreRow,
                SizedBox(height: gap),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[?bestChip, ?lastTen, ?streakChip],
                ),
              ],
            ),
          ),
        );

        // Buttons: Play again first and strong.
        final glow = AnimatedBuilder(
          animation: _reveal,
          builder: (context, child) {
            final a = _reveal.isCompleted
                ? 0.45
                : 0.3 + 0.3 * sin(_reveal.value * 6 * 2 * pi).abs();
            return DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: _gold.withValues(alpha: a),
                    blurRadius: 24,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: child,
            );
          },
          child: FilledButton(
            key: RoundResultIds.again,
            focusNode: _primary,
            autofocus: true,
            style: FilledButton.styleFrom(
              backgroundColor: _gold,
              foregroundColor: _ink,
              minimumSize: Size(short ? 220 : 280, short ? 50 : 62),
              textStyle: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
              shape: const StadiumBorder(),
            ),
            onPressed: again == null ? null : () => _guard(again),
            child: Text(hintedLabel(context, 'Play again', 'Enter')),
          ),
        );
        final againButton = again == null
            ? null
            : (againPrimary
                  ? glow
                  : OutlinedButton(
                      key: RoundResultIds.again,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        minimumSize: Size(tight ? 140 : 220, tight ? 42 : 52),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () => _guard(again),
                      child: Text(hintedLabel(context, 'Play again', 'R')),
                    ));
        final nextButton = next == null
            ? null
            : FilledButton.tonal(
                key: RoundResultIds.next,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  foregroundColor: Colors.white,
                  minimumSize: Size(short ? 200 : 240, short ? 44 : 50),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => _guard(flow.playNext),
                child: Text(
                  hintedLabel(context, 'Next game: $next', 'N'),
                  textAlign: TextAlign.center,
                ),
              );
        final doneButton = TextButton(
          key: RoundResultIds.done,
          style: TextButton.styleFrom(
            foregroundColor: Colors.white70,
            minimumSize: Size(0, tight ? 40 : 46),
          ),
          onPressed: widget.onDone,
          child: Text(hintedLabel(context, 'Done', 'Esc')),
        );
        final buttons = <Widget>[?againButton, ?nextButton, doneButton];
        // The same shared card and countdown; light, so it reads on the dark panel.
        final card = up == null
            ? null
            : Material(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                child: NextTopicCard(
                  key: _cardKey,
                  proposal: up,
                  framed: false,
                  onGo: flow.proposalGo,
                  onStop: flow.proposalStop,
                  closeLabel: 'Stay here',
                ),
              );
        final tagline = BounceIn(
          parent: _reveal,
          begin: 0.55,
          end: 0.9,
          child: text(
            line,
            size: tight ? 14 : 18,
            w: FontWeight.w800,
            c: _lilac,
            key: RoundResultIds.line,
          ),
        );
        final lower = <Widget>[
          tagline,
          SizedBox(height: gap),
          if (card != null) ...[card, SizedBox(height: gap)],
          if (tight)
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: buttons,
            )
          else
            for (var i = 0; i < buttons.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              buttons[i],
            ],
          if (widget.extra != null) ...[SizedBox(height: gap), widget.extra!],
        ];
        final Widget content = sideBySide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: header),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: lower,
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  header,
                  SizedBox(height: gap * 1.2),
                  ...lower,
                ],
              );
        return Focus(
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            if (event.logicalKey == LogicalKeyboardKey.keyR &&
                !againPrimary &&
                again != null) {
              _guard(again);
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.keyN && next != null) {
              _guard(flow.playNext);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(tight ? 8 : 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: sideBySide ? 860 : 460),
                child: Container(
                  key: RoundResultIds.panel,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF3A2A8A), Color(0xFF1B1446)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: _lilac.withValues(alpha: 0.7),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _lilac.withValues(alpha: 0.35),
                        blurRadius: 28,
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: tight ? 8 : 18,
                    ),
                    child: content,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
