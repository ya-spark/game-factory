import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'exam_desk_ids.dart';
import 'rules/desk_calculator.dart';
import 'rules/exam_desk_rules.dart';
import 'ui/desk_calculator_panel.dart';
import 'ui/desk_parts.dart';
import 'ui/desk_report.dart';
import 'ui/desk_style.dart';

enum _Phase { intro, question, end, results, review }

enum _Filter { all, answered, notAnswered, notRead, flagged }

/// The Timed test (docs/SPEC.md, Timed test): answered in any order with the question grid and Flag, nothing marked
/// until the end. The countdown is wall clock time and never pauses; at zero the test closes and is marked.
class DeskTimedScreen extends StatefulWidget {
  const DeskTimedScreen({
    super.key,
    required this.session,
    required this.onExit,
    this.onAnswered,
    this.timeLimit,
    this.reader,
    this.seed,
  });

  /// The questions of the test are the session's questions not answered yet, in order.
  final QuizSession session;
  final VoidCallback onExit;

  /// Called once per question, in order, when the test is finished.
  final void Function(AnswerResult, QuizSession)? onAnswered;
  final Duration? timeLimit;
  final GameReadAloud? reader;
  final int? seed;

  @override
  State<DeskTimedScreen> createState() => _DeskTimedScreenState();
}

class _DeskTimedScreenState extends State<DeskTimedScreen>
    with WidgetsBindingObserver {
  static const String _g = examDeskId;

  late final List<PoolItem> _pool = widget.session.items.sublist(
    min(widget.session.index, widget.session.items.length),
  );
  late final ExamDeskTest _t = ExamDeskTest(
    [for (final p in _pool) p.item],
    seed: widget.seed ?? Random().nextInt(1 << 30),
    timeLimit: widget.timeLimit,
  );
  final DeskCalculator _calc = DeskCalculator();
  final DeskFocusNode _keys = DeskFocusNode();

  _Phase _phase = _Phase.intro;
  _Filter _filter = _Filter.all;
  Timer? _clock;

  /// The wall clock time up to which [_t] has been told.
  DateTime _seen = QuizSession.clock();
  int _shownSeconds = -1;
  bool _timedOut = false;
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
    // The clock went on while the app was away: catch up at once.
    if (state == AppLifecycleState.resumed) _sync();
  }

  // ---- flow ---------------------------------------------------------------------------------------------------

  bool get _running => _phase == _Phase.question || _phase == _Phase.end;

  void _start() {
    if (_phase != _Phase.intro) return;
    if (_t.total == 0) {
      setState(() => _phase = _Phase.results);
      return;
    }
    _t.goTo(0);
    _s.markShown();
    _seen = QuizSession.clock();
    _shownSeconds = _t.secondsLeft;
    _clock = Timer.periodic(const Duration(milliseconds: 250), (_) => _sync());
    setState(() => _phase = _Phase.question);
  }

  /// Takes the real time since the last call off the countdown; at zero the test closes. Returns false then.
  bool _sync() {
    if (!mounted || !_running) return false;
    final now = QuizSession.clock();
    final d = now.difference(_seen);
    _seen = now;
    if (_t.elapse(
      d,
      onQuestion: _phase == _Phase.question ? _t.current : null,
    )) {
      _timeIsUp();
      return false;
    }
    if (_t.secondsLeft != _shownSeconds) {
      setState(() => _shownSeconds = _t.secondsLeft);
    }
    return true;
  }

  void _timeIsUp() {
    _timedOut = true;
    if (_dialog) {
      Navigator.of(context).popUntil((r) => r is! PopupRoute);
    }
    _finish();
  }

  void _stopTyping() {
    _keys.hold = false;
    _typing = false;
    FocusManager.instance.primaryFocus?.unfocus();
  }

  /// Goes to question [target], or to the end page when [target] is the number of questions.
  void _go(int target) {
    if (!_sync()) return;
    if (target < 0 || target > _t.total) return;
    _reader?.stop();
    setState(() {
      _stopTyping();
      if (target == _t.total) {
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
    if (_phase != _Phase.end || !_sync()) return;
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
    // At zero the test has already closed itself.
    if (!ok || !mounted || !_sync()) return;
    _finish();
  }

  /// Marks every question and reports each answer to the container, in order.
  void _finish() {
    if (_t.finished) return;
    _clock?.cancel();
    _reader?.stop();
    _stopTyping();
    final results = _t.finish();
    for (var i = 0; i < results.length; i++) {
      final r = results[i];
      if (_s.finished) break;
      final res = _s.answer(
        correct: r.correct,
        timedOut: _timedOut && !_t.answers[i].answered,
        chosen: r.chosen,
        expected: r.expected,
      );
      // No coins in this game: the callback sees the answer without them.
      widget.onAnswered?.call(deskReport(res, r.timeMs), _s);
    }
    setState(() {
      _results = results;
      _calcOpen = false;
      _phase = _Phase.results;
    });
  }

  Future<void> _leave() async {
    if (_running) {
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
    final r = await deskConfirm(
      context,
      key: key,
      title: title,
      text: text,
      yesKey: yesKey,
      yes: yes,
      noKey: noKey,
      no: no,
    );
    _dialog = false;
    return r;
  }

  void _cycleZoom() =>
      setState(() => _zoom = (_zoom + 1) % examTextScales.length);

  void _read() {
    if (_phase != _Phase.question || _reader == null) return;
    final item = _t.items[_t.current];
    _reader!.read(deskReadText(item), audioRef: item.audio);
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

  Future<void> _enlarge(LessonDiagram figure) async {
    _dialog = true;
    await deskEnlarge(context, figure);
    _dialog = false;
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
    if (item.type != ItemType.mcq || !_sync()) return;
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
            _Phase.intro => _intro(),
            _Phase.question || _Phase.end => _testPage(context),
            _Phase.results => _resultsPage(context),
            _Phase.review => _reviewPage(withBack: true),
          },
        ),
      ),
    );
  }

  // ---- intro ----

  Widget _intro() {
    final n = _t.total;
    return DeskIntro(
      title: 'Timed test',
      summary:
          '$n ${n == 1 ? 'question' : 'questions'} · '
          '${formatClock(_t.limit.inSeconds)} on the clock',
      lines: const [
        'One question on each screen. Answer them in any order.',
        'Nothing is marked until the end.',
        'Flag a question to come back to it. The grid button shows every question.',
        'The clock does not stop, even when you leave this page. At zero the test is marked.',
      ],
      onStart: _start,
      onLeave: _leave,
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
                child: deskBarIcon(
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
              deskBarIcon(
                key: ExamDeskIds.navigator,
                icon: Icons.grid_view,
                tooltip: 'All questions',
                onPressed: _openNavigator,
              ),
            ],
          );
          // Only on the questions that need one.
          final calc = calcOk
              ? deskBarIcon(
                  key: ExamDeskIds.calculator,
                  icon: Icons.calculate_outlined,
                  tooltip: 'Calculator',
                  onPressed: _toggleCalc,
                  on: _calcOpen,
                )
              : const SizedBox.shrink();
          if (compact) {
            return Row(
              children: [
                SizedBox(
                  width: 44,
                  child: deskCloseButton(_leave, color: Colors.white),
                ),
                timer,
                Expanded(child: centre),
                calc,
                deskMoreMenu(
                  zoom: _zoom,
                  canSpeak: _reader != null && q,
                  onZoom: _cycleZoom,
                  onSpeak: _read,
                ),
              ],
            );
          }
          return Row(
            children: [
              deskCloseButton(_leave, color: Colors.white),
              deskBarIcon(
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
                deskBarIcon(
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

  Widget _questionBody(BuildContext context) {
    final i = _t.current;
    return deskZoomed(
      context,
      _zoom,
      DeskQuestionContent(
        number: i + 1,
        answer: _t.answers[i],
        onChanged: () {
          if (_sync()) setState(() {});
        },
        onTyping: _onTyping,
        onFigure: _enlarge,
      ),
    );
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
          onPressed: _back,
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
    return DeskBottomBar(children: buttons);
  }

  // ---- navigator and tiles ----

  Widget _tile(int i, {required Key key, VoidCallback? onTap}) {
    final s = _t.stateOf(i);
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
      enabled: onTap != null,
      label: 'Question ${i + 1}, $state${flagged ? ', flagged' : ''}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: current ? DeskColors.select : DeskColors.line,
              width: current ? 3 : 1.2,
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: Text(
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
    ],
  );

  Future<void> _openNavigator() async {
    if (!_sync()) return;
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
    if (pick != null && mounted) _go(pick);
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
              const Text(
                'You can go back to any question. '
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
                        onTap: () => _go(i),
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

  static const Widget _timeUpNote = Text(
    'Time is up. The test was marked.',
    key: ExamDeskIds.timeUpNote,
    textAlign: TextAlign.center,
    style: DeskText.label,
  );

  Widget _resultsPage(BuildContext context) {
    final total = _results.length;
    if (RoundFlowScope.maybeOf(context) != null) {
      return RoundResults(
        key: ExamDeskIds.results,
        gameId: _g,
        stars: roundStars(correct: _score, total: total),
        correct: _score,
        total: total,
        headline: _timedOut ? 'Time is up' : 'Test finished',
        detail: '$_score of $total right',
        onDone: widget.onExit,
        extra: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_timedOut)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Time is up. The test was marked.',
                  key: ExamDeskIds.timeUpNote,
                  textAlign: TextAlign.center,
                ),
              ),
            OutlinedButton.icon(
              key: ExamDeskIds.reviewOpen,
              onPressed: () => setState(() => _phase = _Phase.review),
              icon: const Icon(Icons.list_alt),
              label: const Text('Review your answers'),
            ),
          ],
        ),
      );
    }
    return Column(
      key: ExamDeskIds.results,
      children: [
        Expanded(child: _reviewPage(withBack: false)),
        KeyedSubtree(
          key: ExamDeskIds.banner,
          child: GameHostScope.of(context)
              .banner(context, GameBannerSlot.postGame),
        ),
      ],
    );
  }

  Widget _reviewPage({required bool withBack}) => DeskReview(
    results: _results,
    onDone: widget.onExit,
    onBack: withBack ? () => setState(() => _phase = _Phase.results) : null,
    note: _timedOut && !withBack ? _timeUpNote : null,
  );
}
