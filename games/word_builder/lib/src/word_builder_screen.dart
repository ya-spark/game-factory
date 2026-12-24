import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:game_core/game_core.dart';

import 'word_builder_ids.dart';

import 'rules/word_builder_rules.dart';

/// Word builder as a registry entry: free, both modes, needs 3 open `word` or `cloze` items.
final MiniGame wordBuilderGame = MiniGame(
  id: wordBuilderId,
  title: 'Word builder',
  itemTypes: const {ItemType.word, ItemType.cloze},
  minPool: 3,
  build: (ctx) => WordBuilderScreen(
    session: ctx.session,
    mode: ctx.mode,
    onExit: ctx.onExit,
    onAnswered: ctx.onAnswered,
    onScore: ctx.onScore,
  ),
);

/// Build the answer from letter tiles, with a hint. One `word` item (or one `cloze` item, a word
/// per gap) is one round. Younger: a wrong letter is greyed out, the word completes by itself, no
/// timer, no failing. Older: build the word and press Check, with a gentle timer. The correct
/// spelling is shown after any miss. Pass `hard: true` for Craft Champion.
class WordBuilderScreen extends StatefulWidget {
  const WordBuilderScreen({
    super.key,
    required this.session,
    required this.mode,
    required this.onExit,
    this.onAnswered,
    this.onScore,
    this.level,
    this.hard = false,
    this.random,
    this.reader,
  });

  final QuizSession session;
  final MiniGameMode mode;
  final VoidCallback onExit;
  final void Function(AnswerResult result, QuizSession session)? onAnswered;
  final void Function(int score)? onScore;

  /// Null: from the theme's level.
  final WordLevel? level;
  final bool hard;
  final Random? random;
  final GameReadAloud? reader;

  @override
  State<WordBuilderScreen> createState() => _WordBuilderScreenState();
}

class _WordBuilderScreenState extends State<WordBuilderScreen>
    with TickerProviderStateMixin {
  late final Random _random = widget.random ?? Random();
  late final SecondsTicker _ticker = SecondsTicker(() {
    if (mounted) setState(() {});
  });
  WordRound? _round;
  int? _roundIndex;
  AnswerResult? _result;
  bool _lastWrong = false;
  GameReadAloud? _reader;
  int _score = 0;
  int _streak = 0;
  bool _scoreSent = false;

  // Juice: a shake on a wrong try, confetti on a finished round, a combo of rounds solved clean.
  late final AnimationController _fx = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final AnimationController _party = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  int _combo = 0;
  int _bestCombo = 0;
  bool _partied = false;
  bool get _calm => reduceMotionOf(context);

  /// The tile under the keyboard cursor; shown once a key has been used.
  int _cursor = 0;
  bool _keyed = false;

  /// The correct spellings of the words missed in this round, shown after a miss.
  final List<String> _missed = [];

  QuizSession get _s => widget.session;
  bool get _study => widget.mode == MiniGameMode.study;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reader = resolveReader(context, widget.reader);
  }

  @override
  void dispose() {
    _ticker.stop();
    _reader?.stop();
    _fx.dispose();
    _party.dispose();
    super.dispose();
  }

  WordLevel _level(BuildContext context) =>
      widget.level ??
      (isYoungerLevel(context)
          ? WordLevel.younger
          : (widget.hard ? WordLevel.hard : WordLevel.older));

  WordRound _roundFor(BuildContext context, PoolItem p, int index) {
    if (_roundIndex != index || _round == null) {
      _roundIndex = index;
      final lvl = _level(context);
      _round = WordRound.fromItem(
        p.item,
        _study && lvl != WordLevel.younger ? WordLevel.older : lvl,
        _random,
      );
      _lastWrong = false;
      _missed.clear();
      _ticker.reset();
      if (_round!.timeLimit != null && !_study) _ticker.start();
      // The letter keys are built from the round: draw once more now that it exists.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    return _round!;
  }

  void _afterMove(WordRound r, {required bool ok, required int slotBefore}) {
    setState(() {
      _lastWrong = !ok;
      if (!ok) {
        _combo = 0;
        HapticFeedback.mediumImpact();
        if (!_calm) _fx.forward(from: 0);
      } else if (r.slotIndex != slotBefore) {
        _combo++;
        _bestCombo = max(_bestCombo, _combo);
        HapticFeedback.lightImpact();
      }
    });
    if (r.slotIndex != slotBefore) _lastWrong = false;
    if (r.complete) _finish(r);
  }

  void _finish(WordRound r) {
    _ticker.stop();
    final passed = _study ? true : r.passed(elapsedSeconds: _ticker.seconds);
    final res = _s.answer(correct: passed);
    if (passed) {
      _score += scoreForAnswer(
        streak: _streak,
        older: r.level != WordLevel.younger,
      );
      context.reportGameScore(score: _score);
      _streak++;
    } else {
      _streak = 0;
    }
    widget.onAnswered?.call(res, _s);
    setState(() => _result = res);
  }

  void _tap(WordRound r, int tile) {
    if (_result != null) return;
    final before = r.slotIndex;
    final ok = r.tap(tile);
    _afterMove(r, ok: ok || r.level != WordLevel.younger, slotBefore: before);
  }

  void _check(WordRound r) {
    if (_result != null) return;
    final before = r.slotIndex;
    final word = r.current?.correct;
    final ok = r.submit();
    if (!ok && word != null && r.built.isEmpty && r.misses > 0) {
      if (!_missed.contains(word)) _missed.add(word);
    }
    _afterMove(r, ok: ok, slotBefore: before);
  }

  void _undo(WordRound r) {
    if (_result != null) return;
    setState(() {
      r.undo();
      _lastWrong = false;
    });
  }

  void _clear(WordRound r) {
    if (_result != null) return;
    setState(() {
      r.clear();
      _lastWrong = false;
    });
  }

  // ---- keyboard (docs/SPEC.md, Keyboard): arrows move over the letters, Enter adds the letter (or goes on),
  // 1 check, 2 undo, 3 clear, Esc leaves ----

  void _onKey(GameInput i) {
    final a = i.action;
    if (a == GameAction.exit) {
      if (!i.repeat) widget.onExit();
      return;
    }
    if (_s.finished && _result == null) {
      if (!i.repeat && (a == GameAction.action || a == GameAction.pause)) {
        widget.onExit();
      }
      return;
    }
    final r = _round;
    if (_result != null) {
      if (!i.repeat && (a == GameAction.action || a == GameAction.pause)) {
        _next();
      }
      return;
    }
    if (r == null || r.current == null) return;
    // A remote has no letters or numbers: down checks the word, up takes the last letter back.
    if (RemoteControl.on && (a == GameAction.down || a == GameAction.up)) {
      if (i.repeat || r.built.isEmpty) return;
      a == GameAction.up ? _undo(r) : _check(r);
      return;
    }
    final n = r.current!.tiles.length;
    final back = a == GameAction.left || a == GameAction.up;
    final fwd = a == GameAction.right || a == GameAction.down;
    if (back || fwd) {
      setState(() {
        _keyed = true;
        _cursor = (_cursor + (back ? -1 : 1)) % n;
      });
    } else if (i.repeat) {
      return;
    } else if (a == GameAction.action) {
      setState(() => _keyed = true);
      if (!r.isUsed(_cursor) && !r.isGreyed(_cursor)) _tap(r, _cursor);
    } else if (a == GameAction.question) {
      final p = _s.items[_s.index];
      _reader?.read(
        (r.hintText ?? '').replaceAll('____', 'blank'),
        audioRef: p.item.audio,
      );
    } else if (a == GameAction.pick1) {
      if (r.built.isNotEmpty) _check(r);
    } else if (a == GameAction.pick2) {
      _undo(r);
    } else if (a == GameAction.pick3) {
      _clear(r);
    }
  }

  /// Typing a letter picks the first free tile that shows it; Backspace takes the last letter back.
  KeyShortcuts get _shortcuts {
    final r = _round;
    if (r == null || r.current == null || _result != null) return const {};
    final tiles = r.current!.tiles;
    final map = <LogicalKeyboardKey, VoidCallback>{
      LogicalKeyboardKey.backspace: () => _undo(r),
    };
    for (var i = 0; i < tiles.length; i++) {
      final t = tiles[i];
      if (t.length != 1 || r.isUsed(i) || r.isGreyed(i)) continue;
      final key = LogicalKeyboardKey.findKeyByKeyId(
        t.toLowerCase().codeUnitAt(0),
      );
      if (key == null || map.containsKey(key)) continue;
      final at = i;
      map[key] = () {
        setState(() {
          _keyed = true;
          _cursor = at;
        });
        _tap(r, at);
      };
    }
    return map;
  }

  void _next() {
    setState(() {
      _result = null;
      _round = null;
      _cursor = 0;
      _combo = 0;
      _bestCombo = 0;
      _partied = false;
    });
    if (_s.finished && !_scoreSent) {
      _scoreSent = true;
      widget.onScore?.call(_score);
    }
  }

  @override
  Widget build(BuildContext context) {
    final answered = _result != null;
    final shownIndex = answered ? _s.index - 1 : _s.index;
    final done = _s.finished && !answered;
    if (done && !_partied && !_calm) {
      _partied = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _party.forward(from: 0);
      });
    }
    return Scaffold(
      key: WordBuilderIds.wordBuilderScreen,
      backgroundColor: JuiceColors.night2,
      appBar: RemoteControl.on
          ? null
          : AppBar(
              backgroundColor: JuiceColors.night,
              foregroundColor: Colors.white,
              title: Text(_study ? 'Word builder: study' : 'Word builder'),
              leadingWidth: KeyedBackButton.width,
              leading: KeyedBackButton(
                key: WordBuilderIds.wordBuilderExit,
                tooltip: 'Leave the game',
                icon: Icons.close,
                onPressed: widget.onExit,
              ),
            ),
      body: JuiceStage(
        child: SafeArea(
          child: KeyedBody(
            onInput: _onKey,
            remoteButtons: done,
            remoteMenu: () {
              final r = _round;
              return [
                if (r != null) ...[
                  RemoteOption(
                    'Check my word',
                    () => _check(r),
                    icon: Icons.check,
                    enabled: r.built.isNotEmpty,
                  ),
                  RemoteOption(
                    'Take a letter back',
                    () => _undo(r),
                    icon: Icons.undo,
                    enabled: r.built.isNotEmpty,
                  ),
                  RemoteOption(
                    'Clear',
                    () => _clear(r),
                    icon: Icons.clear,
                    enabled: r.built.isNotEmpty,
                  ),
                ],
              ];
            },
            shortcuts: _shortcuts,
            extraHints: done || _result != null
                ? const []
                : const [('A-Z', 'pick that letter'), ('Backspace', 'undo')],
            spaceGoesOn: done || _result != null,
            hints: [
              GameAction.left,
              GameAction.right,
              if (RemoteControl.on) ...[GameAction.up, GameAction.down],
              GameAction.action,
              GameAction.pick1,
              GameAction.pick2,
              GameAction.pick3,
              GameAction.question,
              GameAction.exit,
            ],
            words: const {
              GameAction.action: 'add letter',
              GameAction.up: 'take back',
              GameAction.down: 'check',
              GameAction.pick1: 'check, undo, clear',
            },
            child: done
                ? JuiceSummaryFrame(
                    party: _party,
                    child: MiniGameSummary(
                      gameId: 'word_builder',
                      summaryKey: WordBuilderIds.wordBuilderSummary,
                      starsKey: WordBuilderIds.wordBuilderStars,
                      doneKey: WordBuilderIds.wordBuilderNext,
                      correct: _s.report.correct,
                      answered: _s.report.answered,
                      stars: _s.report.stars,
                      showStars: _s.rewardsConfig.starsEnabled && !_study,
                      onDone: widget.onExit,
                    ),
                  )
                : _roundView(context, _s.items[shownIndex], shownIndex),
          ),
        ),
      ),
    );
  }

  Widget _roundView(BuildContext context, PoolItem p, int index) {
    final theme = Theme.of(context);
    final r = _roundFor(context, p, index);
    final slot = r.current;
    final hint = r.hintText ?? '';
    final limit = r.timeLimit;
    final older = r.level != WordLevel.younger;
    final per = r.level.missesPerSlot;
    final allowed = per == null || _study ? 0 : (per * r.total).ceil();
    final chip = juiceChipStyle(context);
    return ScrollOrFit(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              JuiceChip(
                child: Text(
                  'Round ${index + 1} of ${_s.total}'
                  '${r.total > 1 ? ': word ${min(r.slotIndex + 1, r.total)} of ${r.total}' : ''}',
                  key: WordBuilderIds.wordBuilderProgress,
                  style: chip,
                ),
              ),
              JuiceCombo(_combo, calm: _calm),
              JuiceHearts(allowed: allowed, left: max(0, allowed - r.misses)),
              if (_reader != null)
                KeyedIconButton(
                  key: WordBuilderIds.wordBuilderSpeak,
                  tooltip: 'Read the hint aloud',
                  icon: Icons.volume_up,
                  keyName: keyNameOf(context, GameAction.question),
                  onPressed: () => _reader!.read(
                    hint.replaceAll('____', 'blank'),
                    audioRef: p.item.audio,
                  ),
                ),
            ],
          ),
          if (limit != null && !_study) ...[
            const SizedBox(height: 6),
            Semantics(
              label: 'Time ${clock(_ticker.seconds)} of about ${clock(limit)}',
              excludeSemantics: true,
              child: JuiceTimeBar(
                seconds: _ticker.seconds,
                limit: limit,
                label: Text(
                  '${clock(_ticker.seconds)} / ${clock(limit)}',
                  key: WordBuilderIds.wordBuilderTimer,
                  style: chip,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Semantics(
            header: true,
            child: Text(
              hint,
              key: WordBuilderIds.wordBuilderHint,
              style: theme.textTheme.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (slot != null) _builtRow(theme, r, slot),
          if (_lastWrong && _result == null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  older
                      ? 'Not quite. Have another go.'
                      : 'Not that letter. Have another go.',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: JuiceColors.bad,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          if (_missed.isNotEmpty && _result == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'The spelling is: ${_missed.last}',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: JuiceColors.yellow,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const SizedBox(height: 16),
          if (slot != null)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < slot.tiles.length; i++) _tile(theme, r, i),
              ],
            ),
          if (older &&
              slot != null &&
              _result == null &&
              !RemoteControl.on) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton(
                  key: WordBuilderIds.wordBuilderCheck,
                  style: FilledButton.styleFrom(
                    backgroundColor: JuiceColors.good,
                    foregroundColor: JuiceColors.night,
                    disabledBackgroundColor: Colors.white12,
                    disabledForegroundColor: Colors.white54,
                  ),
                  onPressed: r.built.isEmpty ? null : () => _check(r),
                  child: Text(withKey('Check', '1')),
                ),
                OutlinedButton.icon(
                  key: WordBuilderIds.wordBuilderUndo,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white54,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  onPressed: r.built.isEmpty ? null : () => _undo(r),
                  icon: const Icon(Icons.backspace_outlined),
                  label: Text(withKey('Undo', 'Backspace / 2')),
                ),
                OutlinedButton(
                  key: WordBuilderIds.wordBuilderClear,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white54,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  onPressed: r.built.isEmpty ? null : () => _clear(r),
                  child: Text(withKey('Clear', '3')),
                ),
              ],
            ),
          ],
          if (!older &&
              slot != null &&
              _result == null &&
              r.built.isNotEmpty &&
              !RemoteControl.on)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Align(
                alignment: Alignment.center,
                child: OutlinedButton.icon(
                  key: WordBuilderIds.wordBuilderUndo,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white54,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  onPressed: () => _undo(r),
                  icon: const Icon(Icons.backspace_outlined),
                  label: Text(withKey('Undo', 'Backspace / 2')),
                ),
              ),
            ),
          if (_result != null) ..._feedback(theme, r),
        ],
      ),
    );
  }

  /// The word so far, in a lit panel, with a row of empty slots under it (one per letter still to come).
  Widget _builtRow(ThemeData theme, WordRound r, WordSlot slot) {
    final text = r.built;
    final slots = max(slot.correct.length, text.length);
    return AnimatedBuilder(
      animation: _fx,
      builder: (context, _) {
        final shake = _lastWrong && _fx.isAnimating
            ? sin(_fx.value * pi * 7) * 8 * (1 - _fx.value)
            : 0.0;
        return Transform.translate(
          offset: Offset(shake, 0),
          child: Semantics(
            container: true,
            liveRegion: true,
            label: text.isEmpty ? 'Your word is empty' : 'Your word: $text',
            excludeSemantics: true,
            child: Container(
              key: WordBuilderIds.wordBuilderBuilt,
              constraints: const BoxConstraints(minHeight: 84),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: _lastWrong ? JuiceColors.bad : JuiceColors.yellow,
                  width: 3,
                ),
              ),
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      text.isEmpty ? '...' : text,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < slots; i++)
                        Container(
                          width: 22,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i < text.length
                                ? JuiceColors.yellow
                                : Colors.white30,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// A gold keycap with a darker edge below it; it sinks when used.
  Widget _tile(ThemeData theme, WordRound r, int i) {
    final used = r.isUsed(i);
    final greyed = r.isGreyed(i);
    final text = r.current!.tiles[i];
    final big = r.level == WordLevel.younger;
    final enabled = !used && !greyed && _result == null;
    final focused = _keyed && _cursor == i;
    final size = big ? 64.0 : 52.0;
    return Semantics(
      button: true,
      enabled: enabled,
      label: used
          ? 'Letter $text, already used'
          : (greyed ? 'Letter $text, not this one' : 'Letter $text'),
      excludeSemantics: true,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: used ? 0.3 : (greyed ? 0.5 : 1),
        child: Container(
          decoration: BoxDecoration(
            color: JuiceColors.goldDark,
            borderRadius: BorderRadius.circular(14),
            border: focused ? Border.all(color: Colors.white, width: 3) : null,
          ),
          padding: EdgeInsets.only(bottom: used ? 2 : 5),
          child: Material(
            color: JuiceColors.gold,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: WordBuilderIds.wordBuilderTile(i),
              borderRadius: BorderRadius.circular(12),
              onTap: enabled ? () => _tap(r, i) : null,
              child: Container(
                constraints: BoxConstraints(minWidth: size, minHeight: size),
                // No `alignment` on the Container: it stretches the tile to the whole row (B-17).
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    text,
                    style:
                        (big
                                ? theme.textTheme.headlineSmall
                                : theme.textTheme.titleLarge)
                            ?.copyWith(
                              color: JuiceColors.night,
                              fontWeight: FontWeight.w800,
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

  List<Widget> _feedback(ThemeData theme, WordRound r) {
    final res = _result!;
    final answers = [for (final s in r.slots) s.correct];
    if (!_partied && !_calm) {
      _partied = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _party.forward(from: 0);
      });
    }
    final showSpelling = _missed.isNotEmpty || r.misses > 0 || !res.correct;
    return [
      const SizedBox(height: 16),
      JuiceResultCard(
        contentKey: WordBuilderIds.wordBuilderFeedback,
        ok: res.correct,
        title: res.correct ? 'Well built!' : 'Built. Try again for a star.',
        extra: showSpelling ? 'The spelling is: ${answers.join(', ')}' : null,
        explanation: res.explanation,
        stars: !_study && res.stars > 0 ? res.stars : 0,
        bestCombo: _bestCombo,
        party: _party,
        calm: _calm,
        button: FilledButton(
          key: WordBuilderIds.wordBuilderNext,
          onPressed: _next,
          child: KeyedText(
            _s.finished ? 'See results' : 'Next',
            GameAction.action,
            alsoSpace: true,
          ),
        ),
      ),
    ];
  }
}
