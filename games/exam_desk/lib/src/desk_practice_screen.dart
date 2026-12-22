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

enum _Phase { intro, question, results, review }

/// Practice and Revise (docs/SPEC.md): one question, Submit, the marked answer with the worked explanation, Next. No
/// timer, no grid, no flag, no way back. An endless Practice run (the container gives the session a refill) ends like
/// Door runner: when 8 of the last 10 answers are right.
class DeskPracticeScreen extends StatefulWidget {
  const DeskPracticeScreen({
    super.key,
    required this.session,
    required this.onExit,
    this.onAnswered,
    this.revise = false,
    this.reader,
    this.seed,
  });

  final QuizSession session;
  final VoidCallback onExit;

  /// Called after every Submit.
  final void Function(AnswerResult, QuizSession)? onAnswered;
  final bool revise;
  final GameReadAloud? reader;
  final int? seed;

  @override
  State<DeskPracticeScreen> createState() => _DeskPracticeScreenState();
}

class _DeskPracticeScreenState extends State<DeskPracticeScreen> {
  static const String _g = examDeskId;

  final DeskCalculator _calc = DeskCalculator();
  final DeskFocusNode _keys = DeskFocusNode();
  late final Random _random = Random(widget.seed);

  /// Asked for when the round started, so a container that drops the refill later does not change the rules.
  late final bool _endless = !widget.revise && widget.session.endless;

  /// How many questions a fixed round has.
  late final int _fixed = widget.session.total - widget.session.index;

  _Phase _phase = _Phase.intro;
  DeskAnswer? _answer;
  AnswerResult? _result;
  final List<DeskResult> _results = [];

  /// The last answers of an endless run (the shared pass rule).
  DifficultyRecord _window = const DifficultyRecord();
  bool _passed = false;
  bool _calcOpen = false;
  bool _typing = false;
  int _zoom = 0;
  GameReadAloud? _reader;
  bool _askedStartAtOnce = false;

  QuizSession get _s => widget.session;
  int get _score => _results.where((r) => r.correct).length;

  /// The number of the question on screen, from 1.
  int get _number => _results.length + (_result == null ? 1 : 0);
  bool get _last => _passed || _s.finished;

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
    _reader?.stop();
    _keys.dispose();
    super.dispose();
  }

  // ---- flow ---------------------------------------------------------------------------------------------------

  void _start() {
    if (_phase != _Phase.intro) return;
    _fixed; // read before the first answer moves the session on
    if (_endless && _s.finished) _s.extend();
    _load();
  }

  /// Puts the session's next question on screen, or the results when there is none.
  void _load() {
    _reader?.stop();
    _stopTyping();
    final p = _s.current;
    setState(() {
      _result = null;
      _calcOpen = false;
      if (p == null) {
        _phase = _Phase.results;
      } else {
        _answer = DeskAnswer(p.item, random: _random);
        _phase = _Phase.question;
        _s.markShown();
      }
    });
  }

  void _stopTyping() {
    _keys.hold = false;
    _typing = false;
    FocusManager.instance.primaryFocus?.unfocus();
  }

  bool get _canSubmit =>
      _phase == _Phase.question && _result == null && _answer!.answered;

  /// Marks the answer and reports it at once.
  void _submit() {
    if (!_canSubmit) return;
    final a = _answer!;
    _reader?.stop();
    _stopTyping();
    final epoch = _s.queueEpoch;
    final r = _s.answer(
      correct: a.correct,
      chosen: a.chosenText,
      expected: a.expectedText,
    );
    _results.add(
      DeskResult(
        index: _results.length,
        item: a.item,
        correct: a.correct,
        answered: true,
        chosen: a.chosenText,
        expected: a.expectedText,
        timeMs: r.timeMs ?? 0,
      ),
    );
    widget.onAnswered?.call(deskReport(r, r.timeMs), _s);
    if (_endless) _noteAnswer(r.correct, epoch);
    setState(() {
      _result = r;
      _calcOpen = false;
    });
  }

  /// One answer into the run window; tops up the questions of the endless run and sees whether the pass was reached
  /// (here or in the container's progress, which shows as a next-topic proposal). As Door runner does it.
  void _noteAnswer(bool correct, int epochBefore) {
    // The container moved the run (a lower difficulty, another activity): the window starts afresh there.
    _window = _s.queueEpoch != epochBefore
        ? const DifficultyRecord()
        : _window.answer(correct);
    if (_s.endless && _s.total - _s.index < 3) _s.extend();
    final flow = RoundFlowScope.maybeOf(context);
    if (_window.complete || flow?.proposal != null) _passed = true;
  }

  void _next() {
    if (_phase != _Phase.question || _result == null) return;
    if (_passed) {
      _reader?.stop();
      setState(() => _phase = _Phase.results);
    } else {
      _load();
    }
  }

  Future<void> _leave() async {
    if (_phase == _Phase.question) {
      final ok = await deskConfirm(
        context,
        key: ExamDeskIds.exitDialog,
        title: widget.revise ? 'Leave revision?' : 'Leave practice?',
        text: 'The answers you submitted are kept.',
        yesKey: ExamDeskIds.exitConfirm,
        yes: 'Leave',
        noKey: ExamDeskIds.exitCancel,
        no: 'Stay',
      );
      if (!ok || !mounted) return;
    }
    widget.onExit();
  }

  void _cycleZoom() =>
      setState(() => _zoom = (_zoom + 1) % examTextScales.length);

  void _read() {
    if (_phase != _Phase.question || _reader == null) return;
    final item = _answer!.item;
    _reader!.read(deskReadText(item), audioRef: item.audio);
  }

  void _onTyping(bool on) {
    _keys.hold = on;
    if (_typing != on && mounted) setState(() => _typing = on);
  }

  // ---- keyboard (docs/SPEC.md, Keyboard) -----------------------------------------------------------------------

  void _onKey(GameInput i) {
    final a = i.action;
    if (i.repeat) return;
    if (a == GameAction.exit) {
      if (_phase == _Phase.review) {
        setState(() => _phase = _Phase.results);
      } else {
        _leave();
      }
      return;
    }
    // Enter, and Space (nothing here pauses): the main forward button.
    final goOn = a == GameAction.action || a == GameAction.pause;
    switch (_phase) {
      case _Phase.intro:
        if (goOn) _start();
      case _Phase.question:
        if (a == GameAction.question) {
          _read();
        } else if (_result != null) {
          if (goOn || a == GameAction.right) _next();
        } else if (goOn) {
          _submit();
        } else if (a.pickNumber != null) {
          _pickByKey(a.pickNumber! - 1);
        }
      case _Phase.results:
        if (RoundFlowScope.maybeOf(context) == null && goOn) widget.onExit();
      case _Phase.review:
        break;
    }
  }

  void _pickByKey(int i) {
    final a = _answer!;
    if (a.item.type != ItemType.mcq || i >= mcqOptions(a.item).length) return;
    setState(() => a.pick(i));
  }

  List<GameAction> get _hints => switch (_phase) {
    _Phase.intro => const [GameAction.action, GameAction.exit],
    _Phase.question => [
      GameAction.action,
      if (_result == null && _answer!.item.type == ItemType.mcq)
        GameAction.pick1,
      if (_reader != null) GameAction.question,
      GameAction.exit,
    ],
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
          spaceGoesOn: true,
          words: {
            GameAction.pick1: 'answer',
            GameAction.action: _phase != _Phase.question
                ? 'go on'
                : (_result == null ? 'submit' : 'next'),
          },
          child: switch (_phase) {
            _Phase.intro => _intro(),
            _Phase.question => _questionPage(context),
            _Phase.results => _resultsPage(context),
            _Phase.review => _reviewPage(withBack: true),
          },
        ),
      ),
    );
  }

  Widget _intro() {
    final n = _fixed;
    return DeskIntro(
      title: widget.revise ? 'Revise' : 'Practice',
      summary: _endless
          ? 'Until 8 of your last 10 answers are right'
          : '$n ${n == 1 ? 'question' : 'questions'}',
      lines: [
        if (widget.revise) 'Questions from work you have completed.',
        'One question on each screen. Select Submit to mark it.',
        'You see the right answer and how to work it out, then select Next.',
        'There is no timer.',
      ],
      onStart: _start,
      onLeave: _leave,
    );
  }

  Widget _questionPage(BuildContext context) {
    final a = _answer!;
    final r = _result;
    return Column(
      children: [
        _topBar(context),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                Positioned.fill(
                  child: deskZoomed(
                    context,
                    _zoom,
                    DeskQuestionContent(
                      // A new question starts with its text boxes and its scroll position afresh.
                      key: ObjectKey(a),
                      number: _number,
                      answer: a,
                      reveal: r != null,
                      onChanged: () => setState(() {}),
                      onTyping: _onTyping,
                      onFigure: (f) => deskEnlarge(context, f),
                      footer: r == null ? null : _Feedback(result: r),
                    ),
                  ),
                ),
                if (_calcOpen && a.item.calculator && r == null)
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

  /// "N of last 10": ten dots and the count (the endless run).
  Widget _lastTen() {
    final recent = _window.recent;
    final right = _window.rightInWindow;
    return Semantics(
      label: '$right of last 10 right. 8 of 10 finishes the run',
      excludeSemantics: true,
      child: Column(
        key: ExamDeskIds.lastTen,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 10; i++)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < recent.length
                        ? (recent[i]
                              ? const Color(0xFF6FE09A)
                              : const Color(0xFFFF8A80))
                        : Colors.transparent,
                    border: Border.all(
                      color: i < recent.length
                          ? Colors.transparent
                          : Colors.white54,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '$right of last 10',
            key: ExamDeskIds.progress,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final calcOk = _answer!.item.calculator && _result == null;
    return Container(
      key: ExamDeskIds.topBar,
      height: 56,
      color: DeskColors.bar,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: LayoutBuilder(
        builder: (context, box) {
          final compact = box.maxWidth < 560;
          final centre = Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: _endless
                  ? _lastTen()
                  : Text(
                      compact
                          ? '$_number of $_fixed'
                          : 'Question $_number of $_fixed',
                      key: ExamDeskIds.progress,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          );
          final calc = calcOk
              ? deskBarIcon(
                  key: ExamDeskIds.calculator,
                  icon: Icons.calculate_outlined,
                  tooltip: 'Calculator',
                  onPressed: () => setState(() => _calcOpen = !_calcOpen),
                  on: _calcOpen,
                )
              : const SizedBox.shrink();
          return Row(
            children: [
              deskCloseButton(_leave, color: Colors.white),
              if (!compact)
                deskBarIcon(
                  key: ExamDeskIds.zoom,
                  icon: Icons.zoom_in,
                  tooltip:
                      'Text size ${(examTextScales[_zoom] * 100).round()}%',
                  onPressed: _cycleZoom,
                  on: _zoom > 0,
                ),
              Expanded(child: centre),
              if (!compact && _reader != null)
                deskBarIcon(
                  key: ExamDeskIds.speak,
                  icon: Icons.volume_up,
                  tooltip: hintedLabel(
                    context,
                    'Read the question aloud',
                    keyNameOf(context, GameAction.question),
                  ),
                  onPressed: _read,
                ),
              calc,
              if (compact)
                deskMoreMenu(
                  zoom: _zoom,
                  canSpeak: _reader != null,
                  onZoom: _cycleZoom,
                  onSpeak: _read,
                )
              else
                const SizedBox(width: 4),
            ],
          );
        },
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    final done = _result != null;
    String label(String s) => keyHintsVisible(context)
        ? withKey(s, keyNameOf(context, GameAction.action))
        : s;
    final style = FilledButton.styleFrom(
      backgroundColor: DeskColors.bar,
      minimumSize: const Size(160, 44),
    );
    return DeskBottomBar(
      alignment: MainAxisAlignment.end,
      children: [
        if (done)
          FilledButton.icon(
            key: ExamDeskIds.next,
            style: style,
            onPressed: _next,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_forward),
            label: Text(label(_last ? 'See results' : 'Next')),
          )
        else
          FilledButton(
            key: ExamDeskIds.submit,
            style: style,
            onPressed: _canSubmit ? _submit : null,
            child: Text(label('Submit')),
          ),
      ],
    );
  }

  // ---- results and review ----

  String get _headline => _passed
      ? 'You completed it!'
      : (widget.revise ? 'Revision finished' : 'Practice finished');

  Widget _resultsPage(BuildContext context) {
    final total = _results.length;
    if (RoundFlowScope.maybeOf(context) != null) {
      return RoundResults(
        key: ExamDeskIds.results,
        gameId: _g,
        stars: roundStars(correct: _score, total: total),
        correct: _score,
        total: total,
        headline: _headline,
        detail: _passed && _window.complete
            ? '${_window.rightInWindow} of the last ${_window.recent.length} right'
            : '$_score of $total right',
        arcade: _endless,
        lastAnswers: _endless ? _window.recent : null,
        onDone: widget.onExit,
        extra: total == 0
            ? null
            : OutlinedButton.icon(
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
    note: withBack ? null : Text(_headline, style: DeskText.label),
  );
}

/// Right or not, the right answer and the worked explanation, under the marked answers. It scrolls itself into view.
class _Feedback extends StatefulWidget {
  const _Feedback({required this.result});
  final AnswerResult result;

  @override
  State<_Feedback> createState() => _FeedbackState();
}

class _FeedbackState extends State<_Feedback> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 300),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final color = r.correct ? DeskColors.right : DeskColors.wrong;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: ExamDeskIds.feedback,
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: deskBox(border: color, width: 2.5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  r.correct ? Icons.check_circle : Icons.cancel,
                  color: color,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    r.correct ? 'That is right.' : 'That is not right.',
                    key: ExamDeskIds.feedbackTitle,
                    style: DeskText.question,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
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
            if (r.explanation.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(r.explanation, style: DeskText.answer),
            ],
          ],
        ),
      ),
    );
  }
}
