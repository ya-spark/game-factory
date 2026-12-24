import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:game_core/game_core.dart';

import 'sort_bins_art.dart';
import 'sort_bins_ids.dart';
import 'sort_bins_svg_core.dart';
import 'sort_bins_svg_data.dart';

import 'rules/sort_bins_rules.dart';

/// Sort into bins as a registry entry: free, both modes, needs 3 open `category` items.
final MiniGame sortBinsGame = MiniGame(
  id: sortBinsId,
  title: 'Sort into bins',
  itemTypes: const {ItemType.category},
  minPool: 3,
  build: (ctx) => SortBinsScreen(
    session: ctx.session,
    mode: ctx.mode,
    onExit: ctx.onExit,
    onAnswered: ctx.onAnswered,
  ),
);

/// Put each item into the right bin by dragging it, or by tapping the bin (so it works with a
/// screen reader and without fine motor control). One `category` item is one round. A wrong
/// drop never ends the round: the item stays and the child tries again.
class SortBinsScreen extends StatefulWidget {
  const SortBinsScreen({
    super.key,
    required this.session,
    required this.mode,
    required this.onExit,
    this.onAnswered,
    this.level,
    this.hard = false,
    this.random,
    this.reader,
  });

  final QuizSession session;
  final MiniGameMode mode;
  final VoidCallback onExit;
  final void Function(AnswerResult result, QuizSession session)? onAnswered;

  /// Null: from the theme's level. [hard] makes the older level harder (Craft Champion).
  final SortLevel? level;
  final bool hard;
  final Random? random;
  final GameReadAloud? reader;

  @override
  State<SortBinsScreen> createState() => _SortBinsScreenState();
}

class _SortBinsScreenState extends State<SortBinsScreen>
    with TickerProviderStateMixin {
  late final Random _random = widget.random ?? Random();
  late final SecondsTicker _ticker = SecondsTicker(() {
    if (mounted) setState(() {});
  });
  SortRound? _round;
  int? _roundIndex;
  AnswerResult? _result;
  bool _lastWrong = false;
  GameReadAloud? _reader;

  /// The bin under the keyboard cursor; shown once a key has been used.
  int _cursor = 0;
  bool _keyed = false;

  // Juice: a belt slide for each new item, a short effect (pop, shake, confetti), a combo.
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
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
  int? _hitBin;
  int? _missBin;
  int _burstSeed = 1;
  RobotMood _mood = RobotMood.calm;
  bool _partied = false;
  bool _calm = false;

  QuizSession get _s => widget.session;
  bool get _study => widget.mode == MiniGameMode.study;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reader = resolveReader(context, widget.reader);
    _calm = reduceMotionOf(context);
  }

  @override
  void dispose() {
    _ticker.stop();
    _reader?.stop();
    _slide.dispose();
    _fx.dispose();
    _party.dispose();
    super.dispose();
  }

  SortLevel _level(BuildContext context) =>
      widget.level ??
      (isYoungerLevel(context)
          ? SortLevel.younger
          : (widget.hard ? SortLevel.hard : SortLevel.older));

  SortRound _roundFor(BuildContext context, PoolItem p, int index) {
    if (_roundIndex != index || _round == null) {
      _roundIndex = index;
      final lvl = _level(context);
      _round = SortRound.fromItem(
        p.item,
        _study && lvl != SortLevel.younger ? SortLevel.older : lvl,
        _random,
      );
      _lastWrong = false;
      _ticker.reset();
      if (_round!.timeLimit != null && !_study) _ticker.start();
      _combo = 0;
      _bestCombo = 0;
      _mood = RobotMood.calm;
      _slide.value = _calm ? 1 : 0;
      if (!_calm) _slide.forward(from: 0);
    }
    return _round!;
  }

  void _drop(SortRound r, int bin) {
    if (_result != null) return;
    final ok = r.drop(bin);
    setState(() {
      _lastWrong = !ok;
      if (ok) {
        _combo++;
        _bestCombo = max(_bestCombo, _combo);
        _hitBin = bin;
        _missBin = null;
        _mood = RobotMood.happy;
        _burstSeed++;
        HapticFeedback.lightImpact();
        if (!r.complete && !_calm) _slide.forward(from: 0);
      } else {
        _combo = 0;
        _missBin = bin;
        _hitBin = null;
        _mood = RobotMood.sad;
        HapticFeedback.mediumImpact();
      }
    });
    if (!_calm) _fx.forward(from: 0);
    if (r.complete) {
      _ticker.stop();
      final passed = _study ? true : r.passed(elapsedSeconds: _ticker.seconds);
      final res = _s.answer(correct: passed);
      widget.onAnswered?.call(res, _s);
      setState(() => _result = res);
    }
  }

  // ---- keyboard (docs/SPEC.md, Keyboard): up and down (or left and right) move over the bins, Enter drops the
  // item in the bin (or goes on), 1 to 4 drop it in that bin, Esc leaves ----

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
    if (a == GameAction.question) {
      if (!i.repeat && _result == null && _round != null) {
        _readItem(_s.items[_s.index], _round!);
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
    if (r == null) return;
    final n = r.bins.length;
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
      _drop(r, _cursor);
    } else if (a.pickNumber != null && a.pickNumber! <= n) {
      setState(() {
        _keyed = true;
        _cursor = a.pickNumber! - 1;
      });
      _drop(r, _cursor);
    }
  }

  void _readItem(PoolItem p, SortRound r) {
    final prompt = (p.item.json['prompt'] as String?) ?? 'Sort each one.';
    final item = r.current;
    _reader?.read(
      item == null ? prompt : '$prompt ${item.text}',
      audioRef: p.item.audio,
    );
  }

  void _next() => setState(() {
    _result = null;
    _round = null;
    _cursor = 0;
    _hitBin = null;
    _missBin = null;
  });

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
      key: SortBinsIds.sortScreen,
      backgroundColor: SortPalette.night,
      appBar: RemoteControl.on
          ? null
          : AppBar(
              backgroundColor: SortPalette.night,
              foregroundColor: Colors.white,
              title: Text(_study ? 'Sort into bins: study' : 'Sort into bins'),
              leadingWidth: KeyedBackButton.width,
              leading: KeyedBackButton(
                key: SortBinsIds.sortExit,
                tooltip: 'Leave the game',
                icon: Icons.close,
                onPressed: widget.onExit,
              ),
            ),
      body: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (_, b) => _svg(
                b.maxWidth > b.maxHeight
                    ? 'scene_backdrop_desktop'
                    : 'scene_backdrop_tall',
                cover: true,
              ),
            ),
          ),
          SafeArea(
            child: KeyedBody(
              onInput: _onKey,
              remoteButtons: done,
              remoteMenu: () => [
                if (_round != null && _reader != null)
                  RemoteOption(
                    'Read it to me',
                    () => _readItem(_s.items[_s.index], _round!),
                    icon: Icons.volume_up,
                  ),
              ],
              spaceGoesOn: done || _result != null,
              hints: const [
                GameAction.up,
                GameAction.down,
                GameAction.action,
                GameAction.question,
                GameAction.exit,
              ],
              words: const {GameAction.up: 'bins', GameAction.action: 'drop'},
              child: done
                  ? Stack(
                      children: [
                        Center(
                          child: Container(
                            margin: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: MiniGameSummary(
                              gameId: 'sort_bins',
                              summaryKey: SortBinsIds.sortSummary,
                              starsKey: SortBinsIds.sortStars,
                              doneKey: SortBinsIds.sortNext,
                              correct: _s.report.correct,
                              answered: _s.report.answered,
                              stars: _s.report.stars,
                              showStars:
                                  _s.rewardsConfig.starsEnabled && !_study,
                              onDone: widget.onExit,
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _party,
                              builder: (_, _) => CustomPaint(
                                painter: ConfettiPainter(
                                  _party.value,
                                  5,
                                  count: 50,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : _roundView(context, _s.items[shownIndex], shownIndex),
            ),
          ),
        ],
      ),
    );
  }

  Widget _roundView(BuildContext context, PoolItem p, int index) {
    final r = _roundFor(context, p, index);
    final prompt = (p.item.json['prompt'] as String?) ?? 'Sort each one.';
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth > box.maxHeight * 1.2;
        final left = _leftPane(context, p, r, index, prompt, wide);
        final bins = _binsPane(context, r, wide);
        if (wide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: left),
                const SizedBox(width: 12),
                Expanded(flex: 4, child: bins),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight - 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [left, const SizedBox(height: 12), bins],
            ),
          ),
        );
      },
    );
  }

  // ---- left pane: HUD, prompt, robot, belt and crate (or the result) ----

  Widget _leftPane(
    BuildContext context,
    PoolItem p,
    SortRound r,
    int index,
    String prompt,
    bool wide,
  ) {
    final theme = Theme.of(context);
    final stage = _result != null ? _resultCard(theme) : _stage(theme, r, wide);
    final col = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hud(theme, p, r, index),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            prompt,
            key: SortBinsIds.sortPrompt,
            style: theme.textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (wide) Expanded(child: ScrollOrFit(child: stage)) else stage,
      ],
    );
    return col;
  }

  Widget _hud(ThemeData theme, PoolItem p, SortRound r, int index) {
    final limit = r.timeLimit;
    final per = r.level.missesPerItem;
    final allowed = per == null ? 0 : (per * r.total).floor();
    final hearts = max(0, allowed - r.misses);
    final chipStyle = theme.textTheme.labelLarge?.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w700,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _chip(
              Text(
                'Round ${index + 1} of ${_s.total}: '
                '${min(r.index + 1, r.total)} of ${r.total}',
                key: SortBinsIds.sortProgress,
                style: chipStyle,
              ),
            ),
            if (_combo >= 2)
              TweenAnimationBuilder<double>(
                key: ValueKey('combo$_combo'),
                tween: Tween(begin: _calm ? 1 : 1.5, end: 1),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                builder: (_, v, child) =>
                    Transform.scale(scale: v, child: child),
                child: _chip(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: _svg('combo_flame'),
                      ),
                      const SizedBox(width: 2),
                      Text('Combo x$_combo', style: chipStyle),
                    ],
                  ),
                  color: const Color(0xFFD9480F),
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
                          width: 22,
                          height: 22,
                          child: _svg(
                            i < hearts ? 'heart_filled' : 'heart_empty',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (_reader != null)
              KeyedIconButton(
                key: SortBinsIds.sortSpeak,
                tooltip: 'Read the instructions and the item aloud',
                icon: Icons.volume_up,
                keyName: keyNameOf(context, GameAction.question),
                onPressed: () => _readItem(p, r),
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
                        color: v > 0.25 ? SortPalette.good : SortPalette.bad,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${clock(_ticker.seconds)} / ${clock(limit)}',
                  key: SortBinsIds.sortTimer,
                  style: chipStyle,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static const _binNames = ['blue', 'orange', 'green', 'purple'];

  Widget _svg(String name, {bool cover = false}) =>
      SvgArt(name, sortSvg[name]!, cover: cover);

  Widget _chip(Widget child, {Color color = const Color(0x33FFFFFF)}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      );

  /// Robot, belt and the crate that rides in on it.
  Widget _stage(ThemeData theme, SortRound r, bool wide) {
    final item = r.current;
    return AnimatedBuilder(
      animation: Listenable.merge([_slide, _fx]),
      builder: (context, _) {
        final slide = Curves.easeOutCubic.transform(_slide.value);
        final shake = (_missBin != null && _fx.isAnimating)
            ? sin(_fx.value * pi * 6) * 10 * (1 - _fx.value)
            : 0.0;
        return SizedBox(
          height: wide ? 190 : 170,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 30,
                child: CustomPaint(painter: BeltPainter(slide)),
              ),
              Positioned(
                right: 4,
                bottom: 22,
                width: 76,
                height: 76,
                child: _svg('robot_${_mood.name}'),
              ),
              if (item != null)
                Positioned(
                  left: 8 + (1 - slide) * -220,
                  right: 88,
                  bottom: 26,
                  child: Transform.translate(
                    offset: Offset(shake, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _itemTile(theme, item),
                    ),
                  ),
                ),
              if (_lastWrong && _result == null)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'Not that bin. Have another go.',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: SortPalette.bad,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _itemTile(ThemeData theme, SortEntry item) {
    final tile = ConstrainedBox(
      key: SortBinsIds.sortItem,
      constraints: const BoxConstraints(minWidth: 120, maxWidth: 220),
      child: AspectRatio(
        aspectRatio: 2.5,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _svg('crate_card'),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 22, 14, 18),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.text,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: SortPalette.night,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      label: 'Item to sort: ${item.text}. Drag it to a bin, or tap a bin.',
      excludeSemantics: true,
      child: Draggable<int>(
        data: 0,
        feedback: Material(
          color: Colors.transparent,
          child: Transform.rotate(
            angle: 0.06,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: tile,
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.35, child: tile),
        child: tile,
      ),
    );
  }

  // ---- bins ----

  Widget _binsPane(BuildContext context, SortRound r, bool wide) {
    final n = r.bins.length;
    final cols = wide ? (n > 2 ? 2 : 1) : (n >= 4 ? 2 : n);
    final rows = (n / cols).ceil();
    final tiles = [for (var i = 0; i < n; i++) _bin(Theme.of(context), r, i)];
    final table = Column(
      children: [
        for (var row = 0; row < rows; row++)
          Expanded(
            child: Row(
              children: [
                for (var c = 0; c < cols; c++)
                  Expanded(
                    child: row * cols + c < n
                        ? Padding(
                            padding: const EdgeInsets.all(4),
                            child: tiles[row * cols + c],
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
      ],
    );
    final height = wide ? null : rows * (n == 3 ? 150.0 : 132.0);
    return SizedBox(height: height, child: table);
  }

  Widget _bin(ThemeData theme, SortRound r, int i) {
    final name = r.bins[i];
    final color = SortPalette.bins[i % SortPalette.bins.length];
    final keyedHere = _keyed && _cursor == i;
    return DragTarget<int>(
      onAcceptWithDetails: (_) => _drop(r, i),
      builder: (context, candidates, _) {
        final hover = candidates.isNotEmpty;
        return AnimatedBuilder(
          animation: _fx,
          builder: (context, _) {
            final hit = _hitBin == i && _fx.isAnimating;
            final miss = _missBin == i && _fx.isAnimating;
            final pop = hit
                ? 1 + sin(_fx.value * pi) * 0.12
                : (hover ? 1.06 : 1.0);
            final dx = miss
                ? sin(_fx.value * pi * 7) * 6 * (1 - _fx.value)
                : 0.0;
            final open = hover
                ? 1.0
                : (hit ? (1 - _fx.value).clamp(0.0, 1.0) : 0.0);
            return Semantics(
              button: true,
              excludeSemantics: true,
              label: 'Bin: $name',
              onTap: _result == null ? () => _drop(r, i) : null,
              child: Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.scale(
                  scale: pop,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: Material(
                          color: Colors.white.withValues(
                            alpha: hover ? 0.22 : 0.1,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: BorderSide(
                              color: miss
                                  ? SortPalette.bad
                                  : (hover || keyedHere ? Colors.white : color),
                              width: hover || keyedHere || miss ? 4 : 2,
                            ),
                          ),
                          child: InkWell(
                            key: SortBinsIds.sortBin(i),
                            borderRadius: BorderRadius.circular(18),
                            onTap: _result == null ? () => _drop(r, i) : null,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Positioned.fill(
                                          child: _svg(
                                            'bin_${_binNames[i % 4]}_${open > 0.4 ? 'open' : 'closed'}',
                                          ),
                                        ),
                                        if (i < 4 && !RemoteControl.on)
                                          Positioned(
                                            top: 0,
                                            left: 0,
                                            child: KeyCap(label: '${i + 1}'),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      name,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            color: SortPalette.night,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (hit)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: ConfettiPainter(
                                _fx.value,
                                _burstSeed,
                                count: 16,
                                spread: 0.6,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ---- result of one round ----

  Widget _resultCard(ThemeData theme) {
    final r = _result!;
    if (!_partied && !_calm) {
      _partied = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _party.forward(from: 0);
      });
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Semantics(
          liveRegion: true,
          container: true,
          child: Container(
            key: SortBinsIds.sortFeedback,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: _svg(r.correct ? 'robot_happy' : 'robot_calm'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        r.correct
                            ? 'Everything sorted!'
                            : 'Everything sorted. Try again for a star.',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: SortPalette.night,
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
                      color: const Color(0xFFD9480F),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                if (r.explanation.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    r.explanation,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: SortPalette.night,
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
                          tween: Tween(begin: _calm ? 1 : 0, end: 1),
                          duration: Duration(milliseconds: 350 + i * 150),
                          curve: Curves.elasticOut,
                          builder: (_, v, _) => Transform.scale(
                            scale: v,
                            child: SizedBox(
                              width: 34,
                              height: 34,
                              child: _svg('star_gold'),
                            ),
                          ),
                        ),
                      const SizedBox(width: 8),
                      Text(
                        '+${r.stars} ${r.stars == 1 ? 'star' : 'stars'}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: SortPalette.night,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton(
                  key: SortBinsIds.sortNext,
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
    );
  }
}
