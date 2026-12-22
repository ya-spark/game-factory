import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'exam_desk_ids.dart';
import 'rules/desk_calculator.dart';
import 'rules/exam_desk_rules.dart';
import 'ui/desk_answers.dart';
import 'ui/desk_calculator_panel.dart';
import 'ui/desk_style.dart';

/// Exam desk: a calm practice test, one question per screen, answered in any order and marked at Finish
/// (docs/SPEC.md). Free; Game and Study mode; plays exam-only items (two correct options, needed figures).
final MiniGame examDeskGame = MiniGame(
  id: examDeskId,
  title: 'Exam desk',
  itemTypes: examDeskTypes,
  minPool: 20,
  modes: const {MiniGameMode.game, MiniGameMode.study},
  examItems: true,
  build: (ctx) => ExamDeskScreen(
    session: ctx.session,
    onExit: ctx.onExit,
    onAnswered: ctx.onAnswered,
  ),
);

enum _Phase { intro, question, end, results, review }

enum _Filter { all, answered, notAnswered, notRead, flagged }

class ExamDeskScreen extends StatefulWidget {
  const ExamDeskScreen({
    super.key,
    required this.session,
    required this.onExit,
    this.onAnswered,
    this.reader,
    this.seed,
  });

  /// The questions of the test are the session's questions not answered yet, in order.
  final QuizSession session;
  final VoidCallback onExit;

  /// Called once per question, in order, when the test is finished.
  final void Function(AnswerResult, QuizSession)? onAnswered;

  /// Overrides the container's read-aloud (tests); null uses the host's.
  final GameReadAloud? reader;

  /// Seeds the order of series cards and pairs (tests); null: random.
  final int? seed;

  @override
  State<ExamDeskScreen> createState() => _ExamDeskScreenState();
}

/// The keyboard's focus node: while a text box is being used ([hold]) the game does not take the focus back.
class _HoldFocusNode extends FocusNode {
  _HoldFocusNode() : super(debugLabel: 'Exam desk keys');
  bool hold = false;

  @override
  void requestFocus([FocusNode? node]) {
    if (hold && node == null) return;
    super.requestFocus(node);
  }
}

class _ExamDeskScreenState extends State<ExamDeskScreen>
    with WidgetsBindingObserver {
  static const String _g = examDeskId;

  late final List<PoolItem> _pool = widget.session.items.sublist(
    min(widget.session.index, widget.session.items.length),
  );
  late final ExamDeskTest _t = ExamDeskTest([
    for (final p in _pool) p.item,
  ], seed: widget.seed ?? Random().nextInt(1 << 30));
  final DeskCalculator _calc = DeskCalculator();
  final _HoldFocusNode _keys = _HoldFocusNode();

  _Phase _phase = _Phase.intro;
  _Filter _filter = _Filter.all;
  Timer? _clock;
  bool _active = true;
  bool _hideTime = false;
  bool _calcOpen = false;
  bool _typing = false;
  bool _dialog = false;
  int _zoom = 0;
  List<DeskResult> _results = const [];
  GameReadAloud? _reader;
  bool _askedStartAtOnce = false;

  QuizSession get _s => widget.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_askedStartAtOnce) {
      _askedStartAtOnce = true;
      startAtOnceIfAsked(context, () => _phase == _Phase.intro, _start);
    }
    _reader = resolveReader(context, widget.reader);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _reader?.stop();
    _keys.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The clock only runs while the test is on screen.
    _active = state == AppLifecycleState.resumed;
  }

  // ---- flow ---------------------------------------------------------------------------------------------------

  void _start() {
    if (_phase != _Phase.intro) return;
    if (_t.total == 0) {
      setState(() => _phase = _Phase.results);
      return;
    }
    _t.goTo(0);
    _s.markShown();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    setState(() => _phase = _Phase.question);
  }

  void _tick() {
    if (!mounted || !_active) return;
    if (_phase != _Phase.question && _phase != _Phase.end) return;
    final up = _t.tick(
      1,
      onQuestion: _phase == _Phase.question ? _t.current : null,
    );
    setState(() {
      if (up) {
        // Time is up: the answers lock and the test goes to the end page.
        _clock?.cancel();
        _calcOpen = false;
        _stopTyping();
        _reader?.stop();
        if (_dialog) {
          Navigator.of(context).popUntil((r) => r is! PopupRoute);
        }
        _phase = _Phase.end;
      }
    });
  }

  void _stopTyping() {
    _keys.hold = false;
    _typing = false;
    FocusManager.instance.primaryFocus?.unfocus();
  }

  /// Goes to question [target], or to the end page when [target] is the number of questions. Leaving the
  /// non-calculator part asks first and then locks it.
  Future<void> _go(int target) async {
    if (_t.finished || _t.timeUp) return;
    if (target < 0 || target > _t.total) return;
    if (target < _t.total && _t.isLocked(target)) return;
    if (_t.leavesNonCalc(target)) {
      final ok = await _confirm(
        key: ExamDeskIds.leaveDialog,
        title: 'Leaving the non-calculator part',
        text: 'You are leaving the non-calculator part. You cannot come back to these questions.',
        yesKey: ExamDeskIds.leaveConfirm,
        yes: 'Continue',
        noKey: ExamDeskIds.leaveCancel,
        no: 'Stay here',
      );
      if (!ok || !mounted || _t.timeUp) return;
    }
    _reader?.stop();
    setState(() {
      _stopTyping();
      if (target == _t.total) {
        _t.toEnd();
        _phase = _Phase.end;
        _calcOpen = false;
      } else {
        _t.goTo(target);
        _phase = _Phase.question;
        if (!_t.calculatorAllowed(target)) _calcOpen = false;
      }
    });
  }

  void _next() {
    if (_phase == _Phase.question) _go(_t.current + 1);
  }

  void _back() {
    if (_phase == _Phase.question && _t.canGoBack) {
      _go(_t.current - 1);
    } else if (_phase == _Phase.end) {
      _go(_t.total - 1);
    }
  }

  Future<void> _askFinish() async {
    if (_phase != _Phase.end) return;
    if (!_t.timeUp) {
      final left = _t.total - _t.count(DeskQuestionState.answered);
      final ok = await _confirm(
        key: ExamDeskIds.finishDialog,
        title: 'Finish the test?',
        text: left == 0
            ? 'You cannot change your answers after you finish.'
            : '$left ${left == 1 ? 'question is' : 'questions are'} not answered. '
                  'You cannot change your answers after you finish.',
        yesKey: ExamDeskIds.finishConfirm,
        yes: 'Finish',
        noKey: ExamDeskIds.finishCancel,
        no: 'Go back',
      );
      if (!ok || !mounted) return;
    }
    _finish();
  }

  /// Marks every question and reports each answer to the container, in order.
  void _finish() {
    if (_t.finished) return;
    _clock?.cancel();
    final timedOut = _t.timeUp;
    final results = _t.finish();
    for (final r in results) {
      if (_s.finished) break;
      final res = _s.answer(
        correct: r.correct,
        timedOut: timedOut && !r.answered,
        chosen: r.chosen,
        expected: r.expected,
      );
      // No coins in this game: the callback sees the answer without them.
      widget.onAnswered?.call(
        AnswerResult(
          correct: res.correct,
          firstPass: res.firstPass,
          stars: res.stars,
          coins: 0,
          topicCompleted: res.topicCompleted,
          explanation: res.explanation,
          item: res.item,
          chosen: r.chosen,
          expected: r.expected,
          timedOut: res.timedOut,
          timeMs: r.timeMs,
        ),
        _s,
      );
    }
    setState(() {
      _results = results;
      _calcOpen = false;
      _phase = _Phase.results;
    });
  }

  Future<void> _leave() async {
    if (_phase == _Phase.question || _phase == _Phase.end) {
      final ok = await _confirm(
        key: ExamDeskIds.exitDialog,
        title: 'Leave the test?',
        text: 'Your answers will not be marked.',
        yesKey: ExamDeskIds.exitConfirm,
        yes: 'Leave',
        noKey: ExamDeskIds.exitCancel,
        no: 'Stay',
      );
      if (!ok || !mounted) return;
    }
    _clock?.cancel();
    widget.onExit();
  }

  Future<bool> _confirm({
    required Key key,
    required String title,
    required String text,
    required Key yesKey,
    required String yes,
    required Key noKey,
    required String no,
  }) async {
    _dialog = true;
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: key,
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            key: noKey,
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(no),
          ),
          FilledButton(
            key: yesKey,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yes),
          ),
        ],
      ),
    );
    _dialog = false;
    return r ?? false;
  }

  void _cycleZoom() =>
      setState(() => _zoom = (_zoom + 1) % examTextScales.length);

  void _read() {
    if (_phase != _Phase.question || _reader == null) return;
    final item = _t.items[_t.current];
    final b = StringBuffer(deskPrompt(item));
    if (item.type == ItemType.mcq) {
      final o = mcqOptions(item);
      b.write(' The options are: ${o.join('; ')}.');
    } else if (item.type == ItemType.category) {
      b.write(' The groups are: ${categoryNames(item).join('; ')}.');
    }
    _reader!.read(b.toString(), audioRef: item.audio);
  }

  void _toggleCalc() {
    if (_phase != _Phase.question || !_t.calculatorAllowed(_t.current)) {
      return;
    }
    setState(() => _calcOpen = !_calcOpen);
  }

  void _onTyping(bool on) {
    _keys.hold = on;
    if (_typing != on && mounted) setState(() => _typing = on);
  }

  // ---- keyboard (docs/SPEC.md, Keyboard) -----------------------------------------------------------------------

  void _onKey(GameInput i) {
    final a = i.action;
    if (i.repeat && a != GameAction.left && a != GameAction.right) return;
    if (a == GameAction.exit) {
      if (_phase == _Phase.review) {
        setState(() => _phase = _Phase.results);
      } else {
        _leave();
      }
      return;
    }
    switch (_phase) {
      case _Phase.intro:
        if (a == GameAction.action || a == GameAction.pause) _start();
      case _Phase.question:
        if (a == GameAction.right || a == GameAction.action) {
          _next();
        } else if (a == GameAction.left) {
          _back();
        } else if (a == GameAction.question) {
          _read();
        } else if (a.pickNumber != null) {
          _pickByKey(a.pickNumber! - 1);
        }
      case _Phase.end:
        if (a == GameAction.left) _back();
      case _Phase.results:
        if (RoundFlowScope.maybeOf(context) == null &&
            (a == GameAction.action || a == GameAction.pause)) {
          widget.onExit();
        }
      case _Phase.review:
        break;
    }
  }

  void _pickByKey(int i) {
    final q = _t.current;
    final item = _t.items[q];
    if (item.type != ItemType.mcq || !_t.canEdit(q)) return;
    if (i >= mcqOptions(item).length) return;
    setState(() => _t.answers[q].pick(i));
  }

  List<GameAction> get _hints => switch (_phase) {
    _Phase.intro => const [GameAction.action, GameAction.exit],
    _Phase.question => [
      GameAction.left,
      GameAction.right,
      if (_t.items[_t.current].type == ItemType.mcq) GameAction.pick1,
      if (_reader != null) GameAction.question,
      GameAction.exit,
    ],
    _Phase.end => const [GameAction.left, GameAction.exit],
    _Phase.results || _Phase.review => const [GameAction.exit],
  };

  // ---- build --------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: ExamDeskIds.screen,
      backgroundColor: DeskColors.desk,
      body: SafeArea(
        child: KeyedBody(
          focusNode: _keys,
          enabled: !_typing,
          onInput: _onKey,
          hints: _hints,
          spaceGoesOn: _phase == _Phase.intro || _phase == _Phase.results,
          words: const {
            GameAction.left: 'back',
            GameAction.right: 'next',
            GameAction.pick1: 'answer',
            GameAction.action: 'go on',
          },
          child: switch (_phase) {
            _Phase.intro => _intro(context),
            _Phase.question || _Phase.end => _testPage(context),
            _Phase.results => _resultsPage(context),
            _Phase.review => _reviewPage(context, withBack: true),
          },
        ),
      ),
    );
  }

  Widget _banner(GameBannerSlot slot) => KeyedSubtree(
    key: ExamDeskIds.banner,
    child: GameHostScope.of(context).banner(context, slot),
  );

  Widget _closeButton({Color color = DeskColors.ink}) => IconButton(
    key: ExamDeskIds.exit,
    tooltip: 'Leave Exam desk',
    color: color,
    icon: const Icon(Icons.close),
    onPressed: _leave,
  );

  // ---- intro ----

  Widget _intro(BuildContext context) {
    final n = _t.total;
    final part = _t.nonCalcCount;
    return Column(
      children: [
        Align(alignment: Alignment.centerLeft, child: _closeButton()),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              key: ExamDeskIds.intro,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: deskBox(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Practice test',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: DeskColors.bar,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$n ${n == 1 ? 'question' : 'questions'} · '
                        '${formatClock(n * _t.secondsPerQuestion)} on the clock',
                        style: DeskText.label,
                      ),
                      const SizedBox(height: 16),
                      for (final line in [
                        'One question on each screen. Answer them in any order.',
                        'Nothing is marked until you select Finish.',
                        'Flag a question to come back to it. The grid button shows every question.',
                        if (part > 0)
                          'Questions 1 to $part are the non-calculator part. '
                              'Once you leave it, you cannot go back to those questions.',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 3, right: 8),
                                child: Icon(
                                  Icons.check,
                                  size: 18,
                                  color: DeskColors.select,
                                ),
                              ),
                              Expanded(
                                child: Text(line, style: DeskText.answer),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 16),
                      Center(
                        child: FilledButton(
                          key: ExamDeskIds.start,
                          style: FilledButton.styleFrom(
                            backgroundColor: DeskColors.bar,
                            minimumSize: const Size(200, 48),
                          ),
                          onPressed: _start,
                          child: Text(
                            keyedLabel(
                              context,
                              'Start',
                              GameAction.action,
                              respectTouch: true,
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
        ),
        _banner(GameBannerSlot.preGame),
      ],
    );
  }

  // ---- the test page: top bar, body, bottom bar ----

  Widget _testPage(BuildContext context) {
    return Column(
      children: [
        _topBar(context),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                Positioned.fill(
                  child: _phase == _Phase.end
                      ? _endBody(context)
                      : _questionBody(context),
                ),
                if (_calcOpen && _phase == _Phase.question)
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: DeskCalculatorPanel(
                      calculator: _calc,
                      maxHeight: max(120, box.maxHeight - 24),
                      onClose: () => setState(() => _calcOpen = false),
                    ),
                  ),
              ],
            ),
          ),
        ),
        _bottomBar(context),
      ],
    );
  }

  Widget _barIcon({
    required Key key,
    required IconData icon,
    required String tooltip,
    VoidCallback? onPressed,
    bool on = false,
  }) => IconButton(
    key: key,
    tooltip: tooltip,
    onPressed: onPressed,
    color: Colors.white,
    disabledColor: Colors.white38,
    style: on
        ? IconButton.styleFrom(backgroundColor: DeskColors.barLight)
        : null,
    icon: Icon(icon),
  );

  Widget _topBar(BuildContext context) {
    final q = _phase == _Phase.question;
    final calcOk = q && _t.calculatorAllowed(_t.current);
    final zoomPct = (examTextScales[_zoom] * 100).round();
    return Container(
      key: ExamDeskIds.topBar,
      height: 56,
      color: DeskColors.bar,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: LayoutBuilder(
        builder: (context, box) {
          final compact = box.maxWidth < 560;
          final timer = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: DeskColors.barLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.timer_outlined,
                      size: 18,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Semantics(
                      label: _hideTime
                          ? 'Time hidden'
                          : 'Time left ${formatClock(_t.secondsLeft)}',
                      excludeSemantics: true,
                      child: Text(
                        _hideTime ? '' : formatClock(_t.secondsLeft),
                        key: ExamDeskIds.timer,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 40,
                child: _barIcon(
                  key: ExamDeskIds.hideTime,
                  icon: _hideTime ? Icons.visibility : Icons.visibility_off,
                  tooltip: _hideTime ? 'Show time' : 'Hide time',
                  onPressed: () => setState(() => _hideTime = !_hideTime),
                ),
              ),
            ],
          );
          final centre = Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    q
                        ? (compact
                              ? '${_t.current + 1} of ${_t.total}'
                              : 'Question ${_t.current + 1} of ${_t.total}')
                        : 'End of test',
                    key: ExamDeskIds.progress,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              _barIcon(
                key: ExamDeskIds.navigator,
                icon: Icons.grid_view,
                tooltip: 'All questions',
                onPressed: _t.timeUp ? null : _openNavigator,
              ),
            ],
          );
          final calc = _barIcon(
            key: ExamDeskIds.calculator,
            icon: Icons.calculate_outlined,
            tooltip: calcOk
                ? 'Calculator'
                : 'No calculator in this part of the test',
            onPressed: calcOk ? _toggleCalc : null,
            on: _calcOpen,
          );
          if (compact) {
            return Row(
              children: [
                SizedBox(width: 44, child: _closeButton(color: Colors.white)),
                timer,
                Expanded(child: centre),
                calc,
                PopupMenuButton<String>(
                  key: ExamDeskIds.more,
                  tooltip: 'More',
                  iconColor: Colors.white,
                  onSelected: (v) {
                    if (v == 'zoom') _cycleZoom();
                    if (v == 'speak') _read();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      key: ExamDeskIds.moreZoom,
                      value: 'zoom',
                      child: Text('Text size: $zoomPct% (tap to change)'),
                    ),
                    if (_reader != null && q)
                      const PopupMenuItem(
                        key: ExamDeskIds.moreSpeak,
                        value: 'speak',
                        child: Text('Read the question aloud'),
                      ),
                  ],
                ),
              ],
            );
          }
          return Row(
            children: [
              _closeButton(color: Colors.white),
              _barIcon(
                key: ExamDeskIds.zoom,
                icon: Icons.zoom_in,
                tooltip: 'Text size $zoomPct%',
                onPressed: _cycleZoom,
                on: _zoom > 0,
              ),
              const SizedBox(width: 6),
              timer,
              Expanded(child: centre),
              if (_reader != null)
                _barIcon(
                  key: ExamDeskIds.speak,
                  icon: Icons.volume_up,
                  tooltip: hintedLabel(
                    context,
                    'Read the question aloud',
                    keyNameOf(context, GameAction.question),
                  ),
                  onPressed: q ? _read : null,
                ),
              calc,
              const SizedBox(width: 4),
            ],
          );
        },
      ),
    );
  }

  Widget _zoomed(BuildContext context, Widget child) {
    final mq = MediaQuery.of(context);
    final base = mq.textScaler.scale(16) / 16;
    return MediaQuery(
      data: mq.copyWith(
        textScaler: TextScaler.linear(base * examTextScales[_zoom]),
      ),
      child: child,
    );
  }

  Widget _questionBody(BuildContext context) {
    final i = _t.current;
    final item = _t.items[i];
    final locked = !_t.canEdit(i);
    final figure = item.figure;
    final inPart = i < _t.nonCalcCount;
    return _zoomed(
      context,
      SingleChildScrollView(
        key: ExamDeskIds.body,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (inPart)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_note,
                          size: 20,
                          color: DeskColors.muted,
                        ),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Non-calculator part',
                            style: DeskText.small,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (locked)
                  const Padding(
                    key: ExamDeskIds.lockedNote,
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'This question is locked.',
                      style: DeskText.label,
                    ),
                  ),
                if (item.type != ItemType.cloze)
                  Semantics(
                    container: true,
                    liveRegion: true,
                    label: 'Question ${i + 1}. ${deskPrompt(item)}',
                    excludeSemantics: true,
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(
                        deskPrompt(item),
                        key: ExamDeskIds.prompt,
                        style: DeskText.question,
                      ),
                    ),
                  )
                else
                  const Text(
                    'Complete the sentence.',
                    key: ExamDeskIds.prompt,
                    style: DeskText.question,
                  ),
                if (figure != null) ...[
                  const SizedBox(height: 14),
                  _figure(figure),
                ],
                const SizedBox(height: 18),
                DeskAnswerView(
                  key: ValueKey('exam_desk.answer.$i'),
                  answer: _t.answers[i],
                  enabled: !locked,
                  onChanged: () => setState(() {}),
                  onTyping: _onTyping,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Diagrams draw with the light ink of the paper, whatever the container's theme.
  Widget _paper(Widget child) => Theme(
    data: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: DeskColors.bar),
    ),
    child: child,
  );

  Widget _figure(LessonDiagram figure) {
    return LayoutBuilder(
      builder: (context, box) {
        final h = (box.maxWidth * .55).clamp(220.0, 320.0);
        return Semantics(
          button: true,
          label: 'Figure: ${figure.alt}. Tap to enlarge.',
          excludeSemantics: true,
          child: InkWell(
            key: ExamDeskIds.figure,
            onTap: () => _enlarge(figure),
            child: Container(
              height: h,
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: deskBox(),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _paper(LessonDiagramView(figure, minLabel: 13)),
                  ),
                  const Positioned(
                    right: 0,
                    top: 0,
                    child: Icon(
                      Icons.zoom_out_map,
                      size: 20,
                      color: DeskColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _enlarge(LessonDiagram figure) async {
    _dialog = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final size = MediaQuery.sizeOf(ctx);
        return Dialog(
          key: ExamDeskIds.figureDialog,
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.all(12),
          child: SizedBox(
            width: min(size.width - 24, 1100),
            height: max(200, size.height * .8),
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: _paper(LessonDiagramView(figure, minLabel: 16)),
                  ),
                ),
                TextButton(
                  key: ExamDeskIds.figureClose,
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
    _dialog = false;
  }

  Widget _bottomBar(BuildContext context) {
    final hints = keyHintsVisible(context);
    String label(String s, String k) => hints ? withKey(s, k) : s;
    final end = _phase == _Phase.end;
    final i = _t.current;
    final flagged = _t.flagged.contains(i);
    final buttons = <Widget>[
      if (end)
        OutlinedButton.icon(
          key: ExamDeskIds.endBack,
          onPressed: _t.timeUp ? null : _back,
          icon: const Icon(Icons.arrow_back),
          label: Text(label('Back', keyNameOf(context, GameAction.left))),
        )
      else
        OutlinedButton.icon(
          key: ExamDeskIds.back,
          onPressed: _t.canGoBack ? _back : null,
          icon: const Icon(Icons.arrow_back),
          label: Text(label('Back', keyNameOf(context, GameAction.left))),
        ),
      if (!end)
        OutlinedButton.icon(
          key: ExamDeskIds.flag,
          style: OutlinedButton.styleFrom(
            foregroundColor: flagged ? DeskColors.flag : DeskColors.ink,
            side: BorderSide(
              color: flagged ? DeskColors.flag : DeskColors.line,
              width: flagged ? 2 : 1,
            ),
          ),
          onPressed: () => setState(() => _t.toggleFlag(i)),
          icon: Icon(flagged ? Icons.flag : Icons.outlined_flag),
          label: Text(flagged ? 'Flagged' : 'Flag'),
        ),
      if (end)
        FilledButton(
          key: ExamDeskIds.finish,
          style: FilledButton.styleFrom(backgroundColor: DeskColors.bar),
          onPressed: _askFinish,
          child: const Text('Finish'),
        )
      else
        FilledButton.icon(
          key: ExamDeskIds.next,
          style: FilledButton.styleFrom(backgroundColor: DeskColors.bar),
          onPressed: _next,
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_forward),
          label: Text(label('Next', keyNameOf(context, GameAction.right))),
        ),
    ];
    return Container(
      key: ExamDeskIds.bottomBar,
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: DeskColors.line)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final b in buttons) Flexible(child: FittedBox(child: b)),
        ],
      ),
    );
  }

  // ---- navigator and tiles ----

  Widget _tile(int i, {required Key key, VoidCallback? onTap}) {
    final s = _t.stateOf(i);
    final locked = _t.isLocked(i);
    final flagged = _t.flagged.contains(i);
    final current = _phase == _Phase.question && i == _t.current;
    final fill = switch (s) {
      DeskQuestionState.answered => DeskColors.answered,
      DeskQuestionState.notAnswered => DeskColors.notAnswered,
      DeskQuestionState.notRead => DeskColors.notRead,
    };
    final ink = s == DeskQuestionState.answered ? Colors.white : DeskColors.ink;
    final state = switch (s) {
      DeskQuestionState.answered => 'answered',
      DeskQuestionState.notAnswered => 'not answered',
      DeskQuestionState.notRead => 'not read',
    };
    return Semantics(
      key: key,
      button: true,
      enabled: onTap != null && !locked,
      label:
          'Question ${i + 1}, $state${flagged ? ', flagged' : ''}${locked ? ', locked' : ''}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: locked ? null : onTap,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: locked ? const Color(0xFFC9CED6) : fill,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: current ? DeskColors.select : DeskColors.line,
              width: current ? 3 : 1.2,
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: locked
                    ? const Icon(Icons.lock, size: 20, color: DeskColors.muted)
                    : Text(
                        '${i + 1}',
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
              ),
              if (flagged)
                const Positioned(
                  right: 2,
                  top: 2,
                  child: Icon(Icons.flag, size: 16, color: DeskColors.flag),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _legend() => Wrap(
    spacing: 14,
    runSpacing: 6,
    children: [
      for (final (c, t) in [
        (DeskColors.answered, 'Answered'),
        (DeskColors.notAnswered, 'Not answered'),
        (DeskColors.notRead, 'Not read'),
      ])
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: c,
                border: Border.all(color: DeskColors.line),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 4),
            Text(t, style: DeskText.small),
          ],
        ),
      const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag, size: 16, color: DeskColors.flag),
          SizedBox(width: 4),
          Text('Flagged', style: DeskText.small),
        ],
      ),
      const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock, size: 16, color: DeskColors.muted),
          SizedBox(width: 4),
          Text('Locked', style: DeskText.small),
        ],
      ),
    ],
  );

  Future<void> _openNavigator() async {
    if (_t.timeUp) return;
    _stopTyping();
    _dialog = true;
    final pick = await showDialog<int>(
      context: context,
      builder: (ctx) => Dialog(
        key: ExamDeskIds.navigatorDialog,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Questions',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: DeskColors.bar,
                        ),
                      ),
                    ),
                    IconButton(
                      key: ExamDeskIds.navigatorClose,
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                _legend(),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _t.total; i++)
                          _tile(
                            i,
                            key: ExamDeskIds.navTile(i),
                            onTap: () => Navigator.pop(ctx, i),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    _dialog = false;
    if (pick != null && mounted) await _go(pick);
  }

  // ---- end page ----

  bool _passes(int i) => switch (_filter) {
    _Filter.all => true,
    _Filter.answered => _t.stateOf(i) == DeskQuestionState.answered,
    _Filter.notAnswered => _t.stateOf(i) == DeskQuestionState.notAnswered,
    _Filter.notRead => _t.stateOf(i) == DeskQuestionState.notRead,
    _Filter.flagged => _t.flagged.contains(i),
  };

  Widget _endBody(BuildContext context) {
    final up = _t.timeUp;
    final chips = [
      (_Filter.all, 'all', 'All (${_t.total})'),
      (
        _Filter.answered,
        'answered',
        'Answered (${_t.count(DeskQuestionState.answered)})',
      ),
      (
        _Filter.notAnswered,
        'not_answered',
        'Not answered (${_t.count(DeskQuestionState.notAnswered)})',
      ),
      (
        _Filter.notRead,
        'not_read',
        'Not read (${_t.count(DeskQuestionState.notRead)})',
      ),
      (_Filter.flagged, 'flagged', 'Flagged (${_t.flagged.length})'),
    ];
    final shown = [
      for (var i = 0; i < _t.total; i++)
        if (_passes(i)) i,
    ];
    return SingleChildScrollView(
      key: ExamDeskIds.endPage,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'You have reached the end of the test.',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: DeskColors.bar,
                ),
              ),
              const SizedBox(height: 8),
              if (up)
                const Text(
                  'Time is up. Your answers are locked. Select Finish to see how you went.',
                  key: ExamDeskIds.timeUpNote,
                  style: DeskText.answer,
                )
              else
                const Text(
                  'You can go back to any question that is not locked. '
                  'When you are ready, select Finish. Your answers are marked then.',
                  style: DeskText.answer,
                ),
              const SizedBox(height: 20),
              const Text('Progress summary', style: DeskText.label),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (f, id, text) in chips)
                    ChoiceChip(
                      key: ExamDeskIds.endFilter(id),
                      label: Text(text),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _legend(),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                const Text('No questions here.', style: DeskText.small)
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in shown)
                      _tile(
                        i,
                        key: ExamDeskIds.endTile(i),
                        onTap: up ? null : () => _go(i),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- results and review ----

  int get _score => _results.where((r) => r.correct).length;

  Widget _resultsPage(BuildContext context) {
    final total = _results.length;
    if (RoundFlowScope.maybeOf(context) != null) {
      return RoundResults(
        key: ExamDeskIds.results,
        gameId: _g,
        stars: roundStars(correct: _score, total: total),
        correct: _score,
        total: total,
        headline: 'Test finished',
        detail: '$_score of $total right',
        onDone: widget.onExit,
        extra: OutlinedButton.icon(
          key: ExamDeskIds.reviewOpen,
          onPressed: () => setState(() => _phase = _Phase.review),
          icon: const Icon(Icons.list_alt),
          label: const Text('Review your answers'),
        ),
      );
    }
    return Column(
      key: ExamDeskIds.results,
      children: [
        Expanded(child: _reviewPage(context, withBack: false)),
        _banner(GameBannerSlot.postGame),
      ],
    );
  }

  Widget _reviewPage(BuildContext context, {required bool withBack}) {
    final total = _results.length;
    final pct = total == 0 ? 0 : (_score * 100 / total).round();
    return Column(
      children: [
        Container(
          color: DeskColors.bar,
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          child: Row(
            children: [
              if (withBack)
                IconButton(
                  key: ExamDeskIds.reviewBack,
                  tooltip: 'Back to the results',
                  color: Colors.white,
                  onPressed: () => setState(() => _phase = _Phase.results),
                  icon: const Icon(Icons.arrow_back),
                )
              else
                _closeButton(color: Colors.white),
              Expanded(
                child: Text(
                  'You got $_score of $total right ($pct%)',
                  key: ExamDeskIds.score,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            key: ExamDeskIds.review,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            itemCount: _results.length + (withBack ? 0 : 1),
            itemBuilder: (context, n) {
              if (n == _results.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Center(
                    child: FilledButton(
                      key: ExamDeskIds.done,
                      style: FilledButton.styleFrom(
                        backgroundColor: DeskColors.bar,
                        minimumSize: const Size(200, 48),
                      ),
                      onPressed: widget.onExit,
                      child: Text(
                        keyedLabel(
                          context,
                          'Done',
                          GameAction.action,
                          alsoSpace: true,
                          respectTouch: true,
                        ),
                      ),
                    ),
                  ),
                );
              }
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: _reviewCard(_results[n]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _reviewCard(DeskResult r) {
    final item = r.item;
    return Container(
      key: ExamDeskIds.reviewItem(r.index),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: deskBox(
        border: r.correct ? DeskColors.right : DeskColors.wrong,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                r.correct ? Icons.check_circle : Icons.cancel,
                color: r.correct ? DeskColors.right : DeskColors.wrong,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Question ${r.index + 1} · ${r.correct ? 'right' : (r.answered ? 'not right' : 'not answered')}',
                  style: DeskText.label,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(deskPrompt(item), style: DeskText.answer),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(
                  text: 'Your answer: ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: r.chosen ?? 'Not answered'),
              ],
            ),
            style: DeskText.answer,
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(
                  text: 'Right answer: ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: r.expected),
              ],
            ),
            style: DeskText.answer,
          ),
          if (item.explanation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(item.explanation, style: DeskText.small),
          ],
        ],
      ),
    );
  }
}
