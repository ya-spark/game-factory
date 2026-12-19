import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/content/next_topic.dart';
import '../keys/key_labels.dart';
import 'celebrate.dart';
import 'result_ids.dart';

/// Seconds the next-topic screen counts down before it goes on by itself (owner, 19 Dec 2026: one countdown of 5
/// seconds, the same as the Auto select start).
const int kNextTopicSeconds = 5;

/// The ONE next-topic screen of every game (owner, 19 Dec 2026). It says what was just passed, proposes the next
/// topic (in this game, or when this game is finished in another game or Learn), counts down [seconds] seconds and
/// then goes on by itself. "Go now" goes at once, "Stop" stops the clock and leaves the choice to the player.
/// It replaces the old Auto select "Next up" bar and the "Next topic" line of the results, so only one proposal ever shows.
///
/// Keys (printed on the buttons on a laptop, never on a phone): Enter is Go now, S or Esc is Stop. The first half
/// second ignores keys, so an Enter still held from the last answer cannot skip it.
class NextTopicCard extends StatefulWidget {
  const NextTopicCard({
    super.key,
    required this.proposal,
    required this.onGo,
    this.onStop,
    this.onClose,
    this.seconds = kNextTopicSeconds,
    this.framed = true,
    this.closeLabel = 'Stay here',
  });

  final NextTopicProposal proposal;

  /// Goes to the proposed topic (the countdown ends, or Go now). Not called when the proposal has no step.
  final VoidCallback onGo;

  /// The player stopped the countdown (the card stays; "Go now" and the close button remain).
  final VoidCallback? onStop;

  /// Leaves the card without going on (shown after Stop, or at once when nothing is proposed).
  final VoidCallback? onClose;
  final int seconds;
  final bool framed;
  final String closeLabel;

  @override
  State<NextTopicCard> createState() => _NextTopicCardState();
}

class _NextTopicCardState extends State<NextTopicCard>
    with SingleTickerProviderStateMixin {
  /// The pop-up feel (owner, 19 Dec 2026): the card bounces in, the badge bursts with sparkles and a coin pops. One
  /// run of 0.9 s, never repeating; reduced motion shows it settled.
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _popStarted = false;

  late int _left = widget.seconds;
  bool _stopped = false;
  bool _armed = false;
  Timer? _tick;
  Timer? _end;
  Timer? _arm;
  bool _fired = false;
  final FocusNode _focus = FocusNode(debugLabel: 'nextTopic');

  bool get _canGo => widget.proposal.step != null;

  @override
  void initState() {
    super.initState();
    _arm = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _armed = true;
    });
    _startClock();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  /// A new proposal on the same card (the step or the game changed) is a new countdown; the same proposal with new
  /// callbacks, or a rebuilt parent, never restarts or stops it.
  @override
  void didUpdateWidget(NextTopicCard old) {
    super.didUpdateWidget(old);
    final a = old.proposal, b = widget.proposal;
    if (a.step != b.step ||
        a.gameId != b.gameId ||
        old.seconds != widget.seconds) {
      _stopClock();
      _fired = false;
      _stopped = false;
      _left = widget.seconds;
      _startClock();
    }
  }

  /// The end of the countdown is ONE timer of [NextTopicCard.seconds] seconds (so a browser that runs the timers of a
  /// hidden tab late, or in a burst, still ends it once); the one-second ticks only move the number and the ring.
  void _startClock() {
    if (!_canGo) return;
    _end = Timer(Duration(seconds: widget.seconds), () {
      _end = null;
      if (!mounted) return;
      _tick?.cancel();
      _tick = null;
      setState(() => _left = 0);
      _fire();
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_left > 1) setState(() => _left--);
    });
  }

  void _stopClock() {
    _tick?.cancel();
    _tick = null;
    _end?.cancel();
    _end = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_popStarted) {
      _popStarted = true;
      if (celebrateReduced(context)) {
        _pop.value = 1;
      } else {
        _pop.forward();
      }
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    _stopClock();
    _arm?.cancel();
    _focus.dispose();
    super.dispose();
  }

  /// Goes to the proposed topic, at most once per countdown (the end of the clock, Go now and Enter share it).
  void _fire() {
    if (_fired) return;
    _fired = true;
    _stopClock();
    widget.onGo();
  }

  void _go() => _fire();

  void _stop() {
    if (_stopped || _fired) return;
    _stopClock();
    setState(() => _stopped = true);
    widget.onStop?.call();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent || !_armed) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if ((k == LogicalKeyboardKey.enter ||
            k == LogicalKeyboardKey.numpadEnter) &&
        _canGo) {
      _go();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.keyS || k == LogicalKeyboardKey.escape) {
      if (!_stopped && _canGo) {
        _stop();
      } else {
        widget.onClose?.call();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = widget.proposal;
    final short = MediaQuery.sizeOf(context).height < 460;
    final passed = p.passed == null
        ? null
        : '${_cap(p.passed!.label)} passed${p.passedTitle == null ? '!' : ' in ${p.passedTitle}!'}';
    final String headline;
    if (p.everythingDone || p.gameDone) {
      headline = 'You have done all the excitement in this game';
    } else {
      headline = passed ?? 'Next topic';
    }
    final next = p.step == null
        ? null
        : '${p.activityTitle ?? 'Next topic'}, ${p.step!.difficulty.label}'
              '${p.sameGame ? '' : ' in ${p.gameTitle}'}';
    final sub = p.everythingDone
        ? 'Every topic is done at every difficulty. Pick any topic to keep practising.'
        : 'Next: $next';
    final countdown = _stopped ? 'Stopped' : 'Starting in $_left';
    final hints = keyHintsVisible(context);
    final body = Padding(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: short ? 10 : 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            label:
                '$headline. ${p.everythingDone ? '' : '$sub. '}'
                '${_canGo ? 'Starting in ${widget.seconds} seconds. Press Stop to stay.' : ''}',
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (passed != null && (p.gameDone || p.everythingDone)) ...[
                    Text(
                      passed,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (!short) ...[
                    // The burst paints beyond the icon's own box (no extra height in the layout).
                    SizedBox(
                      height: 54,
                      child: OverflowBox(
                        maxHeight: 130,
                        maxWidth: 160,
                        child: CelebrationBurst(
                          key: NextTopicIds.burst,
                          size: 124,
                          color: const Color(0xFFFFC740),
                          delay: 0.15,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              BounceIn(
                                parent: _pop,
                                begin: 0.1,
                                end: 0.7,
                                child: Icon(
                                  p.gameDone || p.everythingDone
                                      ? Icons.emoji_events_rounded
                                      : (p.passed != null
                                            ? Icons.military_tech_rounded
                                            : Icons.arrow_circle_right_rounded),
                                  size: 52,
                                  color: scheme.primary,
                                ),
                              ),
                              if (p.passed != null) ...[
                                const SizedBox(width: 6),
                                SizedBox(
                                  height: 40,
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: CoinPop(
                                      t: CurvedAnimation(
                                        parent: _pop,
                                        curve: const Interval(0.4, 1.0),
                                      ),
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  Text(
                    headline,
                    key: p.gameDone || p.everythingDone
                        ? NextTopicIds.allDone
                        : NextTopicIds.headline,
                    style:
                        (short
                                ? theme.textTheme.titleMedium
                                : theme.textTheme.titleLarge)
                            ?.copyWith(fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sub,
                    key: NextTopicIds.next,
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  if (_canGo) ...[
                    const SizedBox(height: 10),
                    _Clock(
                      seconds: widget.seconds,
                      left: _left,
                      stopped: _stopped,
                      label: countdown,
                    ),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(height: short ? 8 : 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              if (_canGo)
                FilledButton(
                  key: NextTopicIds.go,
                  style: FilledButton.styleFrom(
                    minimumSize: Size(short ? 140 : 160, 48),
                  ),
                  onPressed: _go,
                  child: Text(hints ? 'Go now (Enter)' : 'Go now'),
                ),
              if (_canGo && !_stopped)
                OutlinedButton(
                  key: NextTopicIds.stop,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: _stop,
                  child: Text(hints ? 'Stop (S)' : 'Stop'),
                ),
              if ((_stopped || !_canGo) && widget.onClose != null)
                TextButton(
                  key: NextTopicIds.close,
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: widget.onClose,
                  child: Text(widget.closeLabel),
                ),
            ],
          ),
        ],
      ),
    );
    final pops = CurvedAnimation(
      parent: _pop,
      curve: const Interval(0, 0.55, curve: Curves.elasticOut),
    );
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      // A short bounce-in of the whole pop-up, with a glow while it settles.
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.9, end: 1).animate(pops),
        child: AnimatedBuilder(
          animation: _pop,
          builder: (context, child) => DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(
                    alpha: 0.22 + 0.3 * sin(_pop.value * pi),
                  ),
                  blurRadius: 24,
                ),
              ],
            ),
            child: child,
          ),
          child: Material(
            key: NextTopicIds.card,
            color: widget.framed ? scheme.surface : Colors.transparent,
            elevation: widget.framed ? 2 : 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: body,
          ),
        ),
      ),
    );
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// The countdown: a ring that empties over the seconds and the words "Starting in 3". Reduce-motion safe: it only
/// changes once a second (no animation).
class _Clock extends StatelessWidget {
  const _Clock({
    required this.seconds,
    required this.left,
    required this.stopped,
    required this.label,
  });
  final int seconds;
  final int left;
  final bool stopped;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 30,
          height: 30,
          child: CircularProgressIndicator(
            key: NextTopicIds.ring,
            value: stopped ? 1 : left / seconds,
            strokeWidth: 4,
            color: stopped ? scheme.outline : scheme.primary,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          key: NextTopicIds.countdown,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: stopped ? scheme.outline : scheme.onSurface,
          ),
        ),
      ],
    );
  }
}

/// A full-page host for [NextTopicCard] (the container shows it when a game has no results screen of its own).
class NextTopicScreen extends StatelessWidget {
  const NextTopicScreen({
    super.key,
    required this.proposal,
    required this.onGo,
    this.onStop,
    this.onClose,
    this.closeLabel = 'Stay here',
  });
  final NextTopicProposal proposal;
  final VoidCallback onGo;
  final VoidCallback? onStop;
  final VoidCallback? onClose;
  final String closeLabel;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: NextTopicCard(
          proposal: proposal,
          onGo: onGo,
          onStop: onStop,
          onClose: onClose,
          closeLabel: closeLabel,
        ),
      ),
    ),
  );
}
