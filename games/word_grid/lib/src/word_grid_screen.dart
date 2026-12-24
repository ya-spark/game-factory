import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:game_core/game_core.dart';

import 'word_grid_ids.dart';
import 'rules/word_grid_rules.dart';

/// Word search and crossword from the open `word` items: free with ads, Game and Study mode.
/// The child picks which to play on the start screen. [harder] is for Champion;
/// [coinLocked] makes it a 200-coin permanent unlock instead of free with ads.
MiniGame wordGridGameFor({bool harder = false, bool coinLocked = false}) =>
    MiniGame(
      id: wordGridId,
      title: 'Word search and crossword',
      itemTypes: const {ItemType.word},
      accepts: (p) => gridWordFromItem(p.item) != null,
      minPool: 4,
      access: coinLocked ? GameAccess.coins : GameAccess.freeWithAds,
      coinPrice: coinLocked ? 200 : 0,
      build: (ctx) => WordGridScreen(
        session: ctx.session,
        onExit: ctx.onExit,
        onAnswered: ctx.onAnswered,
        onScore: ctx.onScore,
        level: levelForSession(ctx.session, harder: harder),
        study: ctx.mode == MiniGameMode.study,
      ),
    );

final MiniGame wordGridGame = wordGridGameFor();

enum _Phase { intro, play, results }

class WordGridScreen extends StatefulWidget {
  const WordGridScreen({
    super.key,
    required this.session,
    required this.onExit,
    required this.level,
    this.study = false,
    this.onAnswered,
    this.onScore,
    this.random,
    this.reader,
  });
  final QuizSession session;
  final VoidCallback onExit;
  final MiniGameLevel level;

  /// Study mode: calm, no timer, the words are listed.
  final bool study;
  final void Function(AnswerResult, QuizSession)? onAnswered;
  final void Function(int)? onScore;
  final Random? random;
  final GameReadAloud? reader;

  @override
  State<WordGridScreen> createState() => _WordGridScreenState();
}

class _WordGridScreenState extends State<WordGridScreen>
    with TickerProviderStateMixin {
  static const _g = wordGridId;
  late final Random _random = widget.random ?? Random();
  _Phase _phase = _Phase.intro;
  WordGrid? _grid;
  final Set<String> _found = {};
  final Set<String> _missed = {};
  int _score = 0;
  int _streak = 0;
  String _message = '';
  bool _messageBad = false;

  // Juice: a pop and confetti when a word is found, confetti on the results.
  late final AnimationController _fx = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final AnimationController _party = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  bool _partied = false;
  bool get _calm => reduceMotionOf(context);
  bool _scoreSent = false;
  SecondsTicker? _ticker;
  int _left = 0;
  GameReadAloud? _reader;

  // Word search selection.
  (int, int)? _anchor;
  (int, int)? _hover;

  // Crossword entry.
  int? _clue;
  List<String> _bank = [];
  final List<int> _typed = [];

  // Keyboard cursor (shown once a key has been used): a cell in a word search, a clue or a bank letter in a crossword.
  bool _keyed = false;
  (int, int) _kcell = (0, 0);
  int _kclue = 0;
  int _kletter = 0;

  WordGridSettings get _st => WordGridSettings.forLevel(widget.level);
  bool get _timed =>
      widget.level.older && !widget.study && _st.secondsPerRound > 0;
  bool get _showWords => !widget.level.older || widget.study;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reader = resolveReader(context, widget.reader);
  }

  @override
  void dispose() {
    _ticker?.stop();
    _reader?.stop();
    _fx.dispose();
    _party.dispose();
    super.dispose();
  }

  void _start(GridKind kind) {
    final words = leadingGridWords([
      for (final p in widget.session.items) p.item,
    ]);
    final grid = buildWordGrid(kind, words, _st, _random);
    setState(() {
      _grid = grid;
      _phase = _Phase.play;
      _left = _st.secondsPerRound;
    });
    if (grid == null) return;
    if (_timed) {
      _ticker = SecondsTicker(() {
        if (!mounted) return;
        setState(() => _left--);
        if (_left <= 0) _finish();
      })..start();
    }
  }

  void _found1(PlacedWord w, {required bool clean}) {
    _found.add(w.word.id);
    if (!clean) _missed.add(w.word.id);
    if (clean) {
      _score += scoreForAnswer(streak: _streak, older: widget.level.older);
      context.reportGameScore(score: _score);
      _streak++;
    }
    _message = 'Found ${w.word.word}!';
    _messageBad = false;
    HapticFeedback.lightImpact();
    if (!_calm) _fx.forward(from: 0);
    if (_found.length == _grid!.placed.length) _finish();
  }

  void _miss(String msg) {
    _streak = 0;
    _message = msg;
    _messageBad = true;
    HapticFeedback.mediumImpact();
  }

  void _finish() {
    if (_phase == _Phase.results) return;
    _ticker?.stop();
    _reader?.stop();
    final g = _grid!;
    final s = widget.session;
    for (final w in g.placed.toList()..sort((a, b) => _order(a) - _order(b))) {
      if (s.finished) break;
      final ok = _found.contains(w.word.id) && !_missed.contains(w.word.id);
      widget.onAnswered?.call(s.answer(correct: ok), s);
    }
    if (!_scoreSent) {
      _scoreSent = true;
      widget.onScore?.call(_score);
    }
    setState(() => _phase = _Phase.results);
    if (!_calm && !_partied) {
      _partied = true;
      _party.forward(from: 0);
    }
  }

  int _order(PlacedWord w) =>
      widget.session.items.indexWhere((p) => p.id == w.word.id);

  // ---- keyboard (docs/SPEC.md, Keyboard): arrows move the cursor, Enter taps it (first then last letter of a word,
  // a clue, a bank letter), 1 and 2 start a word search or a crossword, Esc steps back or leaves ----

  void _onKey(GameInput i) {
    final a = i.action;
    switch (_phase) {
      case _Phase.intro:
        if (i.repeat) return;
        if (a == GameAction.exit) {
          widget.onExit();
        } else if (a == GameAction.action ||
            a == GameAction.pause ||
            a == GameAction.pick1) {
          _start(GridKind.wordSearch);
        } else if (a == GameAction.pick2) {
          _start(GridKind.crossword);
        }
      case _Phase.results:
        if (!i.repeat &&
            (a == GameAction.action ||
                a == GameAction.pause ||
                a == GameAction.exit)) {
          widget.onExit();
        }
      case _Phase.play:
        final g = _grid;
        if (g == null) {
          if (!i.repeat && a == GameAction.exit) widget.onExit();
          return;
        }
        final dx = a == GameAction.left ? -1 : (a == GameAction.right ? 1 : 0);
        final dy = a == GameAction.up ? -1 : (a == GameAction.down ? 1 : 0);
        if (dx != 0 || dy != 0) {
          setState(() {
            _keyed = true;
            if (g.kind == GridKind.wordSearch) {
              _kcell = (
                (_kcell.$1 + dy).clamp(0, g.rows - 1),
                (_kcell.$2 + dx).clamp(0, g.cols - 1),
              );
            } else if (_clue == null) {
              final n = g.placed.length;
              if (n > 0) _kclue = (_kclue + (dy != 0 ? dy : dx)) % n;
            } else if (_bank.isNotEmpty) {
              _kletter = (_kletter + (dx != 0 ? dx : dy)) % _bank.length;
            }
          });
        } else if (i.repeat) {
          return;
        } else if (a == GameAction.exit) {
          if (g.kind == GridKind.wordSearch && _anchor != null) {
            setState(() => _anchor = null);
          } else if (g.kind == GridKind.crossword && _clue != null) {
            setState(() {
              _clue = null;
              _typed.clear();
            });
          } else {
            widget.onExit();
          }
        } else if (a == GameAction.action) {
          setState(() => _keyed = true);
          if (g.kind == GridKind.wordSearch) {
            _cellTap(_kcell);
          } else if (_clue == null) {
            if (_kclue < g.placed.length) _pickClue(_kclue);
            _kletter = 0;
          } else if (_kletter < _bank.length) {
            _typeLetter(_kletter);
            if (_clue != null) {
              final next = List.generate(
                _bank.length,
                (j) => j,
              ).where((j) => !_typed.contains(j)).toList();
              _kletter = next.isEmpty ? 0 : next.first;
            }
          }
        }
    }
  }

  /// Fixed keys on the buttons: E finishes the round; in a crossword, Backspace undoes and a letter picks that
  /// letter from the bank.
  KeyShortcuts get _shortcuts {
    final g = _grid;
    if (_phase != _Phase.play || g == null) return const {};
    final map = <LogicalKeyboardKey, VoidCallback>{
      LogicalKeyboardKey.keyE: _finish,
    };
    if (g.kind == GridKind.crossword && _clue != null) {
      map[LogicalKeyboardKey.backspace] = () {
        if (_typed.isNotEmpty) setState(_typed.removeLast);
      };
      for (var j = 0; j < _bank.length; j++) {
        final t = _bank[j];
        if (t.length != 1 || _typed.contains(j)) continue;
        final key = LogicalKeyboardKey.findKeyByKeyId(
          t.toLowerCase().codeUnitAt(0),
        );
        if (key == null || key == LogicalKeyboardKey.keyE) continue;
        if (map.containsKey(key)) continue;
        final at = j;
        map[key] = () => _typeLetter(at);
      }
    }
    return map;
  }

  List<GameAction> get _hints => _phase == _Phase.play
      ? const [
          GameAction.left,
          GameAction.right,
          GameAction.up,
          GameAction.down,
          GameAction.action,
          GameAction.exit,
        ]
      : const [GameAction.action, GameAction.exit];

  // ---- Word search ----

  void _cellTap((int, int) c) {
    final a = _anchor;
    if (a == null) {
      setState(() => _anchor = c);
    } else {
      _trySelect(a, c);
    }
  }

  void _trySelect((int, int) a, (int, int) b) {
    final g = _grid!;
    final w = a == b ? null : wordForSelection(g, a, b);
    setState(() {
      _anchor = null;
      _hover = null;
      if (w != null && !_found.contains(w.word.id)) {
        _found1(w, clean: true);
      } else if (a != b) {
        _miss('That is not one of the words. Try another line.');
      }
    });
  }

  (int, int)? _cellAt(Offset p, double cell) {
    final g = _grid!;
    final r = (p.dy / cell).floor(), c = (p.dx / cell).floor();
    return r < 0 || c < 0 || r >= g.rows || c >= g.cols ? null : (r, c);
  }

  // ---- Crossword ----

  void _pickClue(int i) {
    final w = _grid!.placed[i];
    if (_found.contains(w.word.id)) return;
    setState(() {
      _clue = i;
      _typed.clear();
      _bank = w.word.word.split('')..shuffle(_random);
      _message = '';
    });
  }

  void _typeLetter(int i) {
    if (_clue == null || _typed.contains(i)) return;
    setState(() => _typed.add(i));
    final w = _grid!.placed[_clue!];
    if (_typed.length < w.word.word.length) return;
    final typed = _typed.map((j) => _bank[j]).join();
    setState(() {
      if (crosswordAnswerMatches(w, typed)) {
        _found1(w, clean: !_missed.contains(w.word.id));
        _clue = null;
        _bank = [];
      } else {
        _missed.add(w.word.id);
        _miss('Not quite. Try the letters again.');
      }
      _typed.clear();
    });
  }

  // ---- Views ----

  Widget _banner(GameBannerSlot slot) => KeyedSubtree(
    key: GameIds.mgBanner(_g),
    child: GameHostScope.of(context).banner(context, slot),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: GameIds.mgScreen(_g),
      backgroundColor: JuiceColors.night2,
      appBar: RemoteControl.on
          ? null
          : AppBar(
              backgroundColor: JuiceColors.night,
              foregroundColor: Colors.white,
              title: const Text('Word search and crossword'),
              leadingWidth: KeyedBackButton.width,
              leading: KeyedBackButton(
                key: GameIds.mgExit(_g),
                tooltip: 'Leave Word search and crossword',
                icon: Icons.close,
                onPressed: widget.onExit,
              ),
            ),
      body: JuiceStage(
        child: SafeArea(
          child: KeyedBody(
            onInput: _onKey,
            remoteButtons: _phase != _Phase.play,
            remoteStep: _phase,
            // Back first lets go of the first letter or the open clue, as Escape does.
            remoteMenu:
                _phase != _Phase.play ||
                    _grid == null ||
                    _anchor != null ||
                    _clue != null
                ? null
                : () => [
                    RemoteOption('Finish round', _finish, icon: Icons.flag),
                  ],
            shortcuts: _shortcuts,
            extraHints: _phase == _Phase.play && _grid != null
                ? [
                    if (_grid!.kind == GridKind.crossword && _clue != null)
                      ('A-Z', 'pick that letter'),
                    if (_grid!.kind == GridKind.crossword && _clue != null)
                      ('Backspace', 'undo'),
                    ('E', 'finish round'),
                  ]
                : const [],
            hints: _hints,
            spaceGoesOn: _phase != _Phase.play,
            words: const {GameAction.action: 'pick'},
            child: switch (_phase) {
              _Phase.intro => _intro(context),
              _Phase.play => _grid == null ? _noGrid(context) : _play(context),
              _Phase.results => _results(context),
            },
          ),
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              key: GameIds.mgIntro(_g),
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final ch in 'WORDS'.split(''))
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: _keycap(theme, ch, 44),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    forRemote(
                      'Word search: tap the first and last letter of a hidden word, '
                          'or drag across it. Crossword: tap a clue, then tap its letters in order.',
                      'Word search: press OK on the first and on the last letter of a hidden word. '
                          'Crossword: choose a clue, then its letters in order.',
                    ),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: JuiceColors.good,
                      foregroundColor: JuiceColors.night,
                    ),
                    key: GameIds.mgStart(_g),
                    onPressed: () => _start(GridKind.wordSearch),
                    child: Text(withKey('Word search', 'Enter / Space / 1')),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: JuiceColors.sky,
                      foregroundColor: JuiceColors.night,
                    ),
                    key: WordGridIds.mgStartAlt(_g),
                    onPressed: () => _start(GridKind.crossword),
                    child: Text(withKey('Crossword', '2')),
                  ),
                ],
              ),
            ),
          ),
        ),
        _banner(GameBannerSlot.preGame),
      ],
    );
  }

  /// A gold keycap with a darker edge under it.
  Widget _keycap(
    ThemeData theme,
    String text,
    double size, {
    bool used = false,
  }) => Container(
    decoration: BoxDecoration(
      color: JuiceColors.goldDark,
      borderRadius: BorderRadius.circular(size * 0.25),
    ),
    padding: EdgeInsets.only(bottom: used ? 2 : 4),
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: JuiceColors.gold,
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      child: Text(
        text,
        style: theme.textTheme.titleLarge?.copyWith(
          color: JuiceColors.night,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.5,
        ),
      ),
    ),
  );

  Widget _noGrid(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'There are not enough words that fit a grid yet. Try another game.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: GameIds.mgDone(_g),
            onPressed: widget.onExit,
            child: KeyedText('Done', GameAction.action, alsoSpace: true),
          ),
        ],
      ),
    ),
  );

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final r = widget.session.report;
    // The web: stars, score, streak, Next game and Play again (B-20 point 5).
    if (RoundFlowScope.maybeOf(context) != null) {
      return RoundResults(
        key: GameIds.mgResults(_g),
        gameId: _g,
        stars: roundStars(correct: r.correct, total: r.answered),
        correct: r.correct,
        total: r.answered,
        score: _score,
        headline: 'Round finished',
        detail: '${r.correct} of ${r.answered} words found',
        roundStreak: null,
        onDone: widget.onExit,
      );
    }
    return Column(
      children: [
        Expanded(
          child: JuiceSummaryFrame(
            party: _party,
            child: SingleChildScrollView(
              key: GameIds.mgResults(_g),
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    container: true,
                    label:
                        'Round finished. ${r.correct} of ${r.answered} words found. Score $_score.',
                    child: Text(
                      '${r.correct} of ${r.answered} words found',
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Score $_score', key: GameIds.mgScore(_g)),
                  if (widget.session.rewardsConfig.starsEnabled) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${r.stars} stars earned',
                      key: GameIds.mgStars(_g),
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                  if (widget.session.rewardsConfig.starsEnabled &&
                      r.stars > 0) ...[
                    const SizedBox(height: 8),
                    JuiceStarRow(r.stars, calm: _calm),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    key: GameIds.mgDone(_g),
                    onPressed: widget.onExit,
                    child: KeyedText(
                      'Done',
                      GameAction.action,
                      alsoSpace: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _banner(GameBannerSlot.postGame),
      ],
    );
  }

  Widget _play(BuildContext context) {
    final g = _grid!;
    final theme = Theme.of(context);
    final search = g.kind == GridKind.wordSearch;
    return ScrollOrFit(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              JuiceChip(
                color: const Color(0x552ECC71),
                child: Text(
                  '${_found.length} of ${g.placed.length} found',
                  key: GameIds.mgProgress(_g),
                  style: juiceChipStyle(context),
                ),
              ),
              JuiceCombo(_streak, calm: _calm),
              JuiceChip(
                child: Text(
                  'Score $_score',
                  key: GameIds.mgScore(_g),
                  style: juiceChipStyle(context),
                ),
              ),
              if (_timed)
                JuiceChip(
                  color: _left <= 10
                      ? JuiceColors.orange
                      : const Color(0x33FFFFFF),
                  child: Text(
                    clock(max(0, _left)),
                    key: GameIds.mgTimer(_g),
                    semanticsLabel: 'Time left ${clock(max(0, _left))}',
                    style: juiceChipStyle(context),
                  ),
                ),
            ],
          ),
          if (_timed && _st.secondsPerRound > 0) ...[
            const SizedBox(height: 6),
            JuiceTimeBar(
              seconds: _st.secondsPerRound - max(0, _left),
              limit: _st.secondsPerRound,
              label: const SizedBox.shrink(),
            ),
          ],
          const SizedBox(height: 8),
          _gridView(context, search),
          if (_message.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _message,
                  key: GameIds.mgFeedback(_g),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: _messageBad ? JuiceColors.bad : JuiceColors.yellow,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (search) _wordList(context) else _clueList(context),
          if (!search && _clue != null) _letterBank(context),
          const SizedBox(height: 8),
          if (!RemoteControl.on)
            TextButton(
              key: WordGridIds.mgGiveUp(_g),
              style: TextButton.styleFrom(foregroundColor: Colors.white70),
              onPressed: _finish,
              child: Text(withKey('Finish round', 'E')),
            ),
        ],
      ),
    );
  }

  Widget _gridView(BuildContext context, bool search) {
    final g = _grid!;
    final pal = MiniGamePalette(context);
    return LayoutBuilder(
      builder: (context, box) {
        final cell = (box.maxWidth / g.cols).clamp(22.0, 52.0);
        final foundCells = <(int, int)>{
          for (final w in g.placed)
            if (_found.contains(w.word.id)) ...w.cells,
        };
        final preview = <(int, int)>{
          if (_anchor != null)
            ...(lineBetween(_anchor!, _hover ?? _anchor!) ?? [_anchor!]),
        };
        final clueCells = <(int, int)>{
          if (!search && _clue != null) ...g.placed[_clue!].cells,
        };
        final numbered = {
          for (final w in g.placed)
            if (w.number > 0) (w.row, w.col): w.number,
        };
        final body = Column(
          key: WordGridIds.mgGrid(_g),
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < g.rows; r++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var c = 0; c < g.cols; c++)
                    _cell(
                      pal,
                      g,
                      r,
                      c,
                      cell,
                      search,
                      foundCells,
                      preview,
                      clueCells,
                      numbered[(r, c)],
                    ),
                ],
              ),
          ],
        );
        final label = search
            ? 'Letter grid, ${g.rows} by ${g.cols}. Tap the first and the last letter of a word.'
            : 'Crossword grid. Use the clues below to fill it in.';
        return Center(
          child: Semantics(
            label: label,
            child: search
                ? GestureDetector(
                    onTapUp: (d) {
                      final c = _cellAt(d.localPosition, cell);
                      if (c != null) _cellTap(c);
                    },
                    onPanStart: (d) => setState(() {
                      _anchor = _cellAt(d.localPosition, cell);
                      _hover = _anchor;
                    }),
                    onPanUpdate: (d) {
                      final c = _cellAt(d.localPosition, cell);
                      if (c != null && c != _hover) setState(() => _hover = c);
                    },
                    onPanEnd: (_) {
                      final a = _anchor, b = _hover;
                      if (a != null && b != null && a != b) {
                        _trySelect(a, b);
                      } else {
                        setState(() => _hover = null);
                      }
                    },
                    child: body,
                  )
                : body,
          ),
        );
      },
    );
  }

  Widget _cell(
    MiniGamePalette pal,
    WordGrid g,
    int r,
    int c,
    double size,
    bool search,
    Set<(int, int)> foundCells,
    Set<(int, int)> preview,
    Set<(int, int)> clueCells,
    int? number,
  ) {
    final letter = g.letters[r][c];
    final isFound = foundCells.contains((r, c));
    final empty = letter.isEmpty;
    final show = search || isFound;
    final fill = empty
        ? Colors.transparent
        : isFound
        ? JuiceColors.good
        : preview.contains((r, c))
        ? JuiceColors.yellow
        : clueCells.contains((r, c))
        ? const Color(0xFFBFE6F7)
        : JuiceColors.cream;
    final fg = JuiceColors.night;
    return Container(
      key: WordGridIds.mgCell(_g, r, c),
      width: size,
      height: size,
      decoration: empty
          ? null
          : BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(size * 0.18),
              border: Border.all(
                color: _keyed && search && _kcell == (r, c)
                    ? Colors.white
                    : (isFound ? JuiceColors.night : JuiceColors.goldDark),
                width: _keyed && search && _kcell == (r, c)
                    ? 4
                    : (clueCells.contains((r, c)) ? 2.5 : 1),
              ),
            ),
      child: empty
          ? null
          : Stack(
              children: [
                if (number != null)
                  Positioned(
                    left: 2,
                    top: 0,
                    child: ExcludeSemantics(
                      child: Text(
                        '$number',
                        style: TextStyle(fontSize: 9, color: fg),
                      ),
                    ),
                  ),
                Center(
                  child: show
                      ? ExcludeSemantics(
                          child: FittedBox(
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Text(
                                letter,
                                style: TextStyle(
                                  color: fg,
                                  fontWeight: FontWeight.bold,
                                  fontSize: size * 0.55,
                                ),
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
    );
  }

  /// Word search list: the clue for each word, with the word itself for younger children and
  /// in Study mode. Found words are ticked.
  Widget _wordList(BuildContext context) {
    final g = _grid!;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final w in g.placed)
          Chip(
            backgroundColor: _found.contains(w.word.id)
                ? JuiceColors.good
                : const Color(0x33FFFFFF),
            side: BorderSide.none,
            labelStyle: TextStyle(
              color: _found.contains(w.word.id)
                  ? JuiceColors.night
                  : Colors.white,
              fontWeight: FontWeight.w700,
            ),
            avatar: _found.contains(w.word.id)
                ? const Icon(Icons.check, size: 18, color: JuiceColors.night)
                : null,
            label: Text(
              _found.contains(w.word.id) || _showWords
                  ? '${w.word.word}: ${w.word.hint}'
                  : w.word.hint,
            ),
          ),
      ],
    );
  }

  Widget _clueList(BuildContext context) {
    final g = _grid!;
    return ListTileTheme(
      data: const ListTileThemeData(
        textColor: Colors.white,
        iconColor: JuiceColors.good,
        selectedColor: JuiceColors.yellow,
        selectedTileColor: Color(0x33FFFFFF),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < g.placed.length; i++)
            Builder(
              builder: (_) {
                final w = g.placed[i];
                final done = _found.contains(w.word.id);
                return ListTile(
                  key: WordGridIds.mgClue(_g, i),
                  dense: true,
                  selected:
                      _clue == i || (_keyed && _clue == null && _kclue == i),
                  leading: done ? const Icon(Icons.check) : null,
                  title: Text(
                    '${w.number} ${w.across ? 'across' : 'down'}: ${w.word.hint} (${w.word.word.length} letters)',
                  ),
                  onTap: done ? null : () => _pickClue(i),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _letterBank(BuildContext context) {
    final typed = _typed.map((j) => _bank[j]).join();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Semantics(
            liveRegion: true,
            child: Text(
              typed.isEmpty
                  ? forRemote(
                      'Tap the letters in order',
                      'Choose the letters in order',
                    )
                  : typed,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: 3,
              ),
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < _bank.length; i++)
              Semantics(
                button: true,
                excludeSemantics: true,
                label: 'Letter ${_bank[i]}',
                enabled: !_typed.contains(i),
                onTap: _typed.contains(i) ? null : () => _typeLetter(i),
                child: Material(
                  color: _typed.contains(i)
                      ? const Color(0x55FFC857)
                      : JuiceColors.gold,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: _keyed && _kletter == i
                          ? Colors.white
                          : JuiceColors.goldDark,
                      width: _keyed && _kletter == i ? 4 : 2,
                    ),
                  ),
                  child: InkWell(
                    key: WordGridIds.mgLetter(_g, i),
                    borderRadius: BorderRadius.circular(12),
                    onTap: _typed.contains(i) ? null : () => _typeLetter(i),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      child: Center(
                        child: Text(
                          _bank[i],
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: _typed.contains(i)
                                    ? Colors.white54
                                    : JuiceColors.night,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        TextButton(
          key: WordGridIds.mgUndo(_g),
          style: TextButton.styleFrom(foregroundColor: Colors.white70),
          onPressed: _typed.isEmpty ? null : () => setState(_typed.removeLast),
          child: Text(withKey('Undo', 'Backspace')),
        ),
      ],
    );
  }
}
