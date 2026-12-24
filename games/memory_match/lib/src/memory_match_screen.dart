import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:game_core/game_core.dart';

import 'memory_match_art.dart';
import 'memory_match_ids.dart';

import 'memory_match_two_player.dart';
import 'rules/memory_match_rules.dart';

/// Memory match as a registry entry: free, both modes, needs 3 open `pairs` items.
final MiniGame memoryMatchGame = MiniGame(
  id: memoryMatchId,
  title: 'Memory match',
  itemTypes: const {ItemType.pairs},
  sizes: SizeAccept.shortOnly,
  minPool: 3,
  build: (ctx) => MemoryMatchScreen(
    session: ctx.session,
    mode: ctx.mode,
    onExit: ctx.onExit,
    onAnswered: ctx.onAnswered,
    // Two players take turns on one board (docs/SPEC.md); not in calm Study mode.
    offerTwoPlayers: ctx.mode == MiniGameMode.game,
  ),
);

/// Flip cards to find the pairs. One `pairs` item is one board. Younger children get a few
/// big cards, no timer and no failing; older children get more cards and a gentle clock.
/// Every card is a labelled button, the page scrolls at large text, and nothing depends on colour.
class MemoryMatchScreen extends StatefulWidget {
  const MemoryMatchScreen({
    super.key,
    required this.session,
    required this.mode,
    required this.onExit,
    this.onAnswered,
    this.level,
    this.hard = false,
    this.random,
    this.reader,
    this.mismatchDelay = const Duration(milliseconds: 900),
    this.offerTwoPlayers = false,
  });

  /// Shows the "2 players" choice above the first board.
  final bool offerTwoPlayers;

  final QuizSession session;
  final MiniGameMode mode;
  final VoidCallback onExit;
  final void Function(AnswerResult result, QuizSession session)? onAnswered;

  /// Null: from the theme's level. [hard] makes the older level harder (Craft Champion).
  final MatchLevel? level;
  final bool hard;
  final Random? random;
  final GameReadAloud? reader;

  /// How long a mismatch stays face up.
  final Duration mismatchDelay;

  @override
  State<MemoryMatchScreen> createState() => _MemoryMatchScreenState();
}

class _MemoryMatchScreenState extends State<MemoryMatchScreen>
    with TickerProviderStateMixin {
  late final Random _random = widget.random ?? Random();
  late final SecondsTicker _ticker = SecondsTicker(() {
    if (mounted) setState(() {});
  });
  MemoryMatchBoard? _board;
  int? _boardIndex;
  AnswerResult? _result;
  Timer? _hide;
  GameReadAloud? _reader;
  bool _paused = false;
  bool _twoPlayers = false;
  bool _started = false;

  // Juice: confetti and a pop on a match, a shake on a miss, a combo of matches in a row.
  late final AnimationController _fx = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );
  late final AnimationController _party = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  int _combo = 0;
  int _bestCombo = 0;
  int _seed = 1;
  List<int> _lastMatch = const [];
  bool _partied = false;

  /// The card the keyboard is on (drawn only once a key has been used).
  int _cursor = 0;
  bool _keyboardUsed = false;
  final Map<int, BuildContext> _cardContexts = {};

  QuizSession get _s => widget.session;
  bool get _study => widget.mode == MiniGameMode.study;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reader = resolveReader(context, widget.reader);
  }

  @override
  void dispose() {
    _hide?.cancel();
    _ticker.stop();
    _reader?.stop();
    _fx.dispose();
    _party.dispose();
    super.dispose();
  }

  MatchLevel _level(BuildContext context) =>
      widget.level ??
      (isYoungerLevel(context)
          ? MatchLevel.younger
          : (widget.hard ? MatchLevel.hard : MatchLevel.older));

  MemoryMatchBoard _boardFor(BuildContext context, PoolItem p, int index) {
    if (_boardIndex != index || _board == null) {
      _boardIndex = index;
      final level = _study && _level(context) != MatchLevel.younger
          ? MatchLevel.older
          : _level(context);
      _board = MemoryMatchBoard.fromItem(p.item, level, _random);
      _ticker.reset();
      // Study mode is calm: no clock.
      if (_board!.timeLimit != null && !_study) _ticker.start();
    }
    return _board!;
  }

  void _flip(MemoryMatchBoard b, int i) {
    if (_result != null || _paused) return;
    final before = b.faceUp;
    final o = b.flip(i);
    if (o == FlipOutcome.ignored) return;
    setState(() {
      _started = true;
      if (o == FlipOutcome.match) {
        _combo++;
        _bestCombo = max(_bestCombo, _combo);
        _lastMatch = [...before, i];
        _seed++;
        HapticFeedback.lightImpact();
        if (!reduceMotionOf(context)) _fx.forward(from: 0);
      } else if (o == FlipOutcome.mismatch) {
        _combo = 0;
        _lastMatch = const [];
        HapticFeedback.mediumImpact();
        if (!reduceMotionOf(context)) _fx.forward(from: 0);
      }
    });
    if (o == FlipOutcome.mismatch) {
      _hide?.cancel();
      _hide = Timer(widget.mismatchDelay, () {
        if (!mounted) return;
        setState(b.hideMismatch);
      });
    } else if (b.complete) {
      _ticker.stop();
      final passed = _study ? true : b.passed(elapsedSeconds: _ticker.seconds);
      final r = _s.answer(correct: passed);
      widget.onAnswered?.call(r, _s);
      setState(() => _result = r);
    }
  }

  void _next() => setState(() {
    _result = null;
    _board = null;
    _cursor = 0;
    _combo = 0;
    _bestCombo = 0;
    _lastMatch = const [];
  });

  void _togglePause() {
    final b = _board;
    if (b == null || _result != null || _s.finished) return;
    setState(() => _paused = !_paused);
    if (_paused) {
      _ticker.stop();
    } else if (b.timeLimit != null && !_study) {
      _ticker.start();
    }
  }

  // ---- keyboard (docs/KEYBOARD.md): arrows move over the cards, Enter turns one, Q reads, Space pauses ----

  /// The 1 player / 2 players switch shows before the first card is turned (keys 1 and 2 pick it).
  bool get _toggleShown =>
      widget.offerTwoPlayers &&
      !RemoteControl.on &&
      !_study &&
      !_started &&
      _s.index == 0 &&
      _result == null;

  void _onInput(GameInput i) {
    final b = _board;
    if (i.action == GameAction.exit) {
      if (i.repeat) return;
      // Esc pauses a board (the pause screen offers Leave); elsewhere it leaves.
      if (b != null && _result == null && !_s.finished) {
        _togglePause();
      } else {
        widget.onExit();
      }
      return;
    }
    if (_s.finished && _result == null) {
      // Enter or Space (the pause key) leaves from the results.
      if ((i.action == GameAction.action || i.action == GameAction.pause) &&
          !i.repeat) {
        widget.onExit();
      }
      return;
    }
    if (b == null) return;
    if (i.action == GameAction.pause) {
      if (i.repeat) return;
      // Space is Next while a result shows; it never pauses then (U2).
      if (_result != null) {
        _next();
      } else {
        _togglePause();
      }
      return;
    }
    if (_paused) return;
    if (_toggleShown &&
        !i.repeat &&
        (i.action == GameAction.pick1 || i.action == GameAction.pick2)) {
      setState(() {
        _twoPlayers = i.action == GameAction.pick2;
        if (_twoPlayers) _ticker.stop();
      });
      return;
    }
    final cols = b.columns;
    final count = b.cards.length;
    int? to;
    switch (i.action) {
      case GameAction.left:
        to = _cursor % cols == 0 ? _cursor : _cursor - 1;
      case GameAction.right:
        to = _cursor % cols == cols - 1 || _cursor + 1 >= count
            ? _cursor
            : _cursor + 1;
      case GameAction.up:
        to = _cursor - cols >= 0 ? _cursor - cols : _cursor;
      case GameAction.down:
        to = _cursor + cols < count ? _cursor + cols : _cursor;
      case GameAction.action:
        if (i.repeat) return;
        if (_result != null) {
          _next();
        } else {
          setState(() => _keyboardUsed = true);
          _flip(b, _cursor);
        }
      case GameAction.question:
        _readPrompt();
      default:
        break;
    }
    if (to != null) {
      setState(() {
        _keyboardUsed = true;
        _cursor = to!;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _cardContexts[_cursor];
        if (ctx != null && ctx.mounted) {
          Scrollable.ensureVisible(ctx, duration: Duration.zero);
        }
      });
    }
  }

  void _readPrompt() {
    final item = _s.items[_s.index];
    final prompt = (item.item.json['prompt'] as String?) ?? 'Find the pairs.';
    _reader?.read(prompt, audioRef: item.item.audio);
  }

  @override
  Widget build(BuildContext context) {
    if (_twoPlayers) {
      return MemoryMatchTwoPlayerScreen(
        items: _s.items,
        level: _study ? MatchLevel.older : _level(context),
        random: _random,
        reader: widget.reader,
        mismatchDelay: widget.mismatchDelay,
        onExit: widget.onExit,
      );
    }
    final answered = _result != null;
    final shownIndex = answered ? _s.index - 1 : _s.index;
    final done = _s.finished && !answered;
    final title = _study ? 'Memory match: study' : 'Memory match';
    final wide = keyHintsFit(context);
    return Scaffold(
      key: MemoryMatchIds.matchScreen,
      backgroundColor: RemoteControl.on ? MatchPalette.night : null,
      body: SafeArea(
        child: GameKeyboard(
          onInput: _onInput,
          remoteButtons: done,
          // L leaves from anywhere (the Leave buttons show it).
          shortcuts: {LogicalKeyboardKey.keyL: widget.onExit},
          child: GameFrame(
            // No ad beside the cards while a board is being played.
            showAds: done,
            phoneBanner: null,
            maxWidth: RemoteControl.on ? double.infinity : 780,
            padding: RemoteControl.on
                ? EdgeInsets.zero
                : const EdgeInsets.all(12),
            child: Column(
              children: [
                // No title bar: exit and pause are small controls over the game (R2).
                if (!RemoteControl.on)
                  GameTopBar(
                    title: title,
                    onExit: widget.onExit,
                    exitKey: MemoryMatchIds.matchExit,
                    onPause: done || answered ? null : _togglePause,
                    pauseKey: MemoryMatchIds.matchPause,
                    paused: _paused,
                  ),
                Expanded(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [MatchPalette.night, MatchPalette.night2],
                      ),
                    ),
                    child: Stack(
                      children: [
                        done
                            ? _summary(context)
                            : _board_(
                                context,
                                _s.items[shownIndex],
                                shownIndex,
                              ),
                        if (_paused)
                          PauseOverlay(
                            overlayKey: MemoryMatchIds.matchPaused,
                            resumeKey: MemoryMatchIds.matchResume,
                            onResume: _togglePause,
                            onLeave: widget.onExit,
                            leaveKey: MemoryMatchIds.matchLeave,
                            remoteOptions: [
                              if (_reader != null)
                                RemoteOption(
                                  'Read it to me',
                                  _readPrompt,
                                  icon: Icons.volume_up,
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                if (wide)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: KeyHints(
                      style: RemoteControl.on
                          ? const TextStyle(color: Colors.white)
                          : null,
                      spaceGoesOn: done || _result != null,
                      actions: [
                        if (!done) ...[
                          GameAction.left,
                          GameAction.right,
                          GameAction.up,
                          GameAction.down,
                        ],
                        GameAction.action,
                        if (!done && _reader != null) GameAction.question,
                        if (!done) GameAction.pause,
                      ],
                      extra: [
                        if (_toggleShown) ('1 / 2', 'players'),
                        ('L', 'leave'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summary(BuildContext context) {
    if (!_partied && !reduceMotionOf(context)) {
      _partied = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _party.forward(from: 0);
      });
    }
    return Stack(
      children: [
        Center(
          child: Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: MiniGameSummary(
              gameId: 'memory_match',
              summaryKey: MemoryMatchIds.matchSummary,
              starsKey: MemoryMatchIds.matchStars,
              doneKey: MemoryMatchIds.matchNext,
              correct: _s.report.correct,
              answered: _s.report.answered,
              stars: _s.report.stars,
              showStars: _s.rewardsConfig.starsEnabled && !_study,
              onDone: widget.onExit,
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _party,
              builder: (_, _) => CustomPaint(
                painter: ConfettiPainter(_party.value, 5, count: 50),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chip(Widget child, {Color color = const Color(0x33FFFFFF)}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      );

  Widget _board_(BuildContext context, PoolItem p, int index) {
    final theme = Theme.of(context);
    final b = _boardFor(context, p, index);
    final prompt = (p.item.json['prompt'] as String?) ?? 'Find the pairs.';
    final limit = b.timeLimit;
    // Short landscape window (a phone on its side): tighter padding and cards, so the board fits without scrolling.
    final short = MediaQuery.sizeOf(context).height < 520;
    final chipStyle = theme.textTheme.labelLarge?.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w700,
    );
    final per = b.level.missesPerPair;
    final allowed = per == null ? 0 : (per * b.pairCount).floor();
    final hearts = max(0, allowed - b.misses);
    final found = b.matched.length ~/ 2;
    return ScrollOrFit(
      padding: EdgeInsets.all(short ? 8 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _chip(
                Text(
                  'Board ${index + 1} of ${_s.total}',
                  key: MemoryMatchIds.matchProgress,
                  style: chipStyle,
                ),
              ),
              _chip(
                Text('Pairs $found of ${b.pairCount}', style: chipStyle),
                color: const Color(0x552ECC71),
              ),
              if (_combo >= 2)
                TweenAnimationBuilder<double>(
                  key: ValueKey('combo$_combo'),
                  tween: Tween(
                    begin: reduceMotionOf(context) ? 1 : 1.5,
                    end: 1,
                  ),
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutBack,
                  builder: (_, v, child) =>
                      Transform.scale(scale: v, child: child),
                  child: _chip(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CustomPaint(painter: FlamePainter()),
                        ),
                        const SizedBox(width: 4),
                        Text('Combo x$_combo', style: chipStyle),
                      ],
                    ),
                    color: MatchPalette.orange,
                  ),
                ),
              if (allowed > 0 && !_study)
                Semantics(
                  label: '$hearts of $allowed tries left',
                  excludeSemantics: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < allowed; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CustomPaint(
                              painter: HeartPainter(i < hearts),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (_reader != null)
                KeyedIconButton(
                  key: MemoryMatchIds.matchSpeak,
                  tooltip: 'Read the instructions aloud',
                  icon: Icons.volume_up,
                  keyName: keyNameOf(context, GameAction.question),
                  onPressed: () =>
                      _reader!.read(prompt, audioRef: p.item.audio),
                ),
            ],
          ),
          if (limit != null && !_study) ...[
            const SizedBox(height: 6),
            Semantics(
              label: 'Time ${clock(_ticker.seconds)} of about ${clock(limit)}',
              excludeSemantics: true,
              child: Row(
                children: [
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(
                        end: (1 - _ticker.seconds / limit).clamp(0.0, 1.0),
                      ),
                      duration: const Duration(milliseconds: 900),
                      builder: (_, v, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: v,
                          minHeight: 8,
                          backgroundColor: Colors.white24,
                          color: v > 0.25
                              ? MatchPalette.good
                              : MatchPalette.bad,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${clock(_ticker.seconds)} / ${clock(limit)}',
                    key: MemoryMatchIds.matchTimer,
                    style: chipStyle,
                  ),
                ],
              ),
            ),
          ],
          if (_toggleShown) ...[
            const SizedBox(height: 8),
            Theme(
              data: theme.copyWith(
                segmentedButtonTheme: SegmentedButtonThemeData(
                  style: SegmentedButton.styleFrom(
                    foregroundColor: Colors.white,
                    selectedForegroundColor: MatchPalette.night,
                    selectedBackgroundColor: MatchPalette.yellow,
                  ),
                ),
              ),
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: false,
                    label: Text(
                      '1 player (1)',
                      key: MemoryMatchIds.matchModeOne,
                    ),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(
                      '2 players (2)',
                      key: MemoryMatchIds.matchModeTwo,
                    ),
                  ),
                ],
                selected: {_twoPlayers},
                onSelectionChanged: (v) => setState(() {
                  _twoPlayers = v.first;
                  if (_twoPlayers) _ticker.stop();
                }),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Semantics(
            header: true,
            child: Text(
              prompt,
              key: MemoryMatchIds.matchPrompt,
              style: theme.textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(height: short ? 6 : 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: b.cards.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: b.columns,
              crossAxisSpacing: short ? 6 : 8,
              mainAxisSpacing: short ? 6 : 8,
              mainAxisExtent:
                  (short ? 44 : 96) * MediaQuery.textScalerOf(context).scale(1),
            ),
            itemBuilder: (_, i) => _card(theme, b, i),
          ),
          if (_result != null) ..._feedback(theme, b),
        ],
      ),
    );
  }

  Widget _card(ThemeData theme, MemoryMatchBoard b, int i) {
    final up = b.isFaceUp(i);
    final matched = b.matched.contains(i);
    final miss = up && !matched && b.waitingToHide;
    final card = b.cards[i];
    final calm = reduceMotionOf(context);
    final label = up
        ? (matched ? '${card.text}, matched' : card.text)
        : 'Card ${i + 1}, face down';
    final focused = _keyboardUsed && i == _cursor;
    final edge = focused
        ? Colors.white
        : (matched
              ? MatchPalette.good
              : (miss ? MatchPalette.bad : const Color(0xFFE0A62D)));

    Widget face() => Container(
      decoration: BoxDecoration(
        color: matched ? const Color(0xFFE4F9EC) : MatchPalette.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: edge, width: focused || matched ? 4 : 3),
      ),
      padding: const EdgeInsets.all(6),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (matched)
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(
                  Icons.check_circle,
                  size: 20,
                  color: MatchPalette.good,
                ),
              ),
            Text(
              card.text,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: MatchPalette.night,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );

    Widget back() => Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: focused ? Colors.white : MatchPalette.yellow,
          width: focused ? 4 : 2,
        ),
        image: const DecorationImage(
          image: AssetImage(
            'assets/art/card_back.jpg',
            package: 'game_memory_match',
          ),
          fit: BoxFit.cover,
        ),
      ),
    );

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: label,
      onTap: up ? null : () => _flip(b, i),
      child: Builder(
        builder: (cardContext) {
          _cardContexts[i] = cardContext;
          return AnimatedBuilder(
            animation: _fx,
            builder: (context, _) {
              final shake = miss && _fx.isAnimating
                  ? sin(_fx.value * pi * 7) * 6 * (1 - _fx.value)
                  : 0.0;
              final burst =
                  matched && _lastMatch.contains(i) && _fx.isAnimating;
              return Transform.translate(
                offset: Offset(shake, 0),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: KeyedSubtree(
                        key: MemoryMatchIds.matchCard(i),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: up ? 1 : 0),
                          duration: calm
                              ? Duration.zero
                              : const Duration(milliseconds: 260),
                          builder: (_, v, _) {
                            final showFront = v > 0.5;
                            final angle = v * pi;
                            final pop = matched && burst
                                ? 1 + sin(_fx.value * pi) * 0.1
                                : 1.0;
                            return Transform.scale(
                              scale: pop,
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.001)
                                  ..rotateY(showFront ? angle - pi : angle),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    // The face is in the tree as soon as the card is turned (the back covers it until half way).
                                    if (up || showFront) face(),
                                    if (!showFront) back(),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: up ? null : () => _flip(b, i),
                      ),
                    ),
                    if (burst)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: ConfettiPainter(
                              _fx.value,
                              _seed + i,
                              count: 12,
                              spread: 0.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  List<Widget> _feedback(ThemeData theme, MemoryMatchBoard b) {
    final r = _result!;
    if (!_partied && !reduceMotionOf(context)) {
      _partied = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _party.forward(from: 0);
      });
    }
    final calm = reduceMotionOf(context);
    return [
      const SizedBox(height: 12),
      Stack(
        clipBehavior: Clip.none,
        children: [
          Semantics(
            liveRegion: true,
            container: true,
            child: Container(
              key: MemoryMatchIds.matchFeedback,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        color: MatchPalette.good,
                        size: 28,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          r.correct
                              ? 'All pairs found!'
                              : 'All pairs found. Try again for a star.',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: MatchPalette.night,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_bestCombo >= 2) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Best combo: x$_bestCombo',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: MatchPalette.orange,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                  if (r.explanation.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      r.explanation,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: MatchPalette.night,
                      ),
                    ),
                  ],
                  if (!_study && r.stars > 0) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < r.stars; i++)
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: calm ? 1 : 0, end: 1),
                            duration: Duration(milliseconds: 350 + i * 150),
                            curve: Curves.elasticOut,
                            builder: (_, v, _) => Transform.scale(
                              scale: v,
                              child: SizedBox(
                                width: 34,
                                height: 34,
                                child: CustomPaint(
                                  painter: MatchStarPainter(
                                    MatchPalette.yellow,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        Text(
                          '+${r.stars} ${r.stars == 1 ? 'star' : 'stars'}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: MatchPalette.night,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  FilledButton(
                    key: MemoryMatchIds.matchNext,
                    onPressed: _next,
                    child: KeyedText(
                      _s.finished ? 'See results' : 'Next',
                      GameAction.action,
                      alsoSpace: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _party,
                builder: (_, _) => CustomPaint(
                  painter: ConfettiPainter(_party.value, 77, count: 40),
                ),
              ),
            ),
          ),
        ],
      ),
    ];
  }
}
