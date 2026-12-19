import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'result_ids.dart';
import '../keys/key_labels.dart';
import 'next_up.dart';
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
  });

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

  /// Right answers and answers given in the round. When both are given and the round passed (8 of 10, see
  /// [roundPassed]), the results propose the next activity ([RoundFlow.nextUp]) instead of the next game. Games
  /// with no right or wrong answer leave them null.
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

class _RoundResultsState extends State<RoundResults> {
  String? _dayStreak;
  bool _armed = false;
  Timer? _arm;
  RoundFlow? _flow;
  final FocusNode _primary = FocusNode(debugLabel: 'results.primary');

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
      });
    }
  }

  @override
  void dispose() {
    _arm?.cancel();
    _primary.dispose();
    super.dispose();
  }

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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final passed =
        widget.correct != null &&
        widget.total != null &&
        roundPassed(correct: widget.correct!, total: widget.total!);
    final up = passed ? flow.nextUp : null;
    final next = up == null ? flow.nextGameTitle : up.activity.title;
    final again = widget.onAgain ?? (flow.canPlayAgain ? flow.playAgain : null);
    final stars = widget.stars.clamp(1, widget.starsMax);
    final streak = (widget.roundStreak ?? 0) >= 2
        ? 'Best streak: ${widget.roundStreak} right in a row'
        : _dayStreak;
    final againIsPrimary = next == null && again != null;
    return LayoutBuilder(
      builder: (context, box) {
        final short = box.maxHeight < 380;
        final starSize = short ? 34.0 : 52.0;
        final gap = short ? 6.0 : 12.0;
        final nextButton = next == null
            ? null
            : FilledButton(
                key: up == null ? RoundResultIds.next : RoundResultIds.nextUp,
                focusNode: _primary,
                style: FilledButton.styleFrom(
                  minimumSize: Size(short ? 220 : 260, short ? 48 : 60),
                  textStyle: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: () =>
                    _guard(up == null ? flow.playNext : flow.playNextUp),
                child: Text(
                  hintedLabel(
                    context,
                    up == null
                        ? 'Next game: $next'
                        : (up.sameGame
                              ? 'Next topic: $next'
                              : 'Next topic: $next, in ${up.game.title}'),
                    'Enter',
                  ),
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
        return Focus(
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            if (event.logicalKey == LogicalKeyboardKey.keyR &&
                next != null &&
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
                constraints: const BoxConstraints(maxWidth: 460),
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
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
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: scheme.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: gap * 1.5),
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
                        if (widget.extra != null) ...[
                          SizedBox(height: gap),
                          widget.extra!,
                        ],
                      ],
                    ),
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
