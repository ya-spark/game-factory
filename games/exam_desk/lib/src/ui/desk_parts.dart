/// The pieces the two screens of Exam desk share: the keyboard's focus node, the intro, the question (text, figure,
/// answers), the dialogs, the top bar's buttons and the review of the answers.
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../exam_desk_ids.dart';
import '../rules/exam_desk_rules.dart';
import 'desk_answers.dart';
import 'desk_style.dart';

/// The keyboard's focus node: while a text box is being used ([hold]) the game does not take the focus back.
class DeskFocusNode extends FocusNode {
  DeskFocusNode() : super(debugLabel: 'Exam desk keys');
  bool hold = false;

  @override
  void requestFocus([FocusNode? node]) {
    if (hold && node == null) return;
    super.requestFocus(node);
  }
}

Widget deskCloseButton(
  VoidCallback onPressed, {
  Color color = DeskColors.ink,
}) => IconButton(
  key: ExamDeskIds.exit,
  tooltip: 'Leave Exam desk',
  color: color,
  icon: const Icon(Icons.close),
  onPressed: onPressed,
);

Widget deskBarIcon({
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
  style: on ? IconButton.styleFrom(backgroundColor: DeskColors.barLight) : null,
  icon: Icon(icon),
);

/// The More menu of the compact bar: text size and read aloud.
Widget deskMoreMenu({
  required int zoom,
  required bool canSpeak,
  required VoidCallback onZoom,
  required VoidCallback onSpeak,
}) => PopupMenuButton<String>(
  key: ExamDeskIds.more,
  tooltip: 'More',
  iconColor: Colors.white,
  onSelected: (v) {
    if (v == 'zoom') onZoom();
    if (v == 'speak') onSpeak();
  },
  itemBuilder: (_) => [
    PopupMenuItem(
      key: ExamDeskIds.moreZoom,
      value: 'zoom',
      child: Text(
        'Text size: ${(examTextScales[zoom] * 100).round()}% (tap to change)',
      ),
    ),
    if (canSpeak)
      const PopupMenuItem(
        key: ExamDeskIds.moreSpeak,
        value: 'speak',
        child: Text('Read the question aloud'),
      ),
  ],
);

/// The text read aloud for [item].
String deskReadText(ContentItem item) {
  final b = StringBuffer(deskPrompt(item));
  if (item.type == ItemType.mcq) {
    b.write(' The options are: ${mcqOptions(item).join('; ')}.');
  } else if (item.type == ItemType.category) {
    b.write(' The groups are: ${categoryNames(item).join('; ')}.');
  }
  return b.toString();
}

/// Text size [zoom] (an index of [examTextScales]) for the question area.
Widget deskZoomed(BuildContext context, int zoom, Widget child) {
  final mq = MediaQuery.of(context);
  final base = mq.textScaler.scale(16) / 16;
  return MediaQuery(
    data: mq.copyWith(
      textScaler: TextScaler.linear(base * examTextScales[zoom]),
    ),
    child: child,
  );
}

Future<bool> deskConfirm(
  BuildContext context, {
  required Key key,
  required String title,
  required String text,
  required Key yesKey,
  required String yes,
  required Key noKey,
  required String no,
}) async {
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
  return r ?? false;
}

/// The start page: a title, the size of the round, a few short lines and Start.
class DeskIntro extends StatelessWidget {
  const DeskIntro({
    super.key,
    required this.title,
    required this.summary,
    required this.lines,
    required this.onStart,
    required this.onLeave,
  });
  final String title;
  final String summary;
  final List<String> lines;
  final VoidCallback onStart;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(alignment: Alignment.centerLeft, child: deskCloseButton(onLeave)),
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
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: DeskColors.bar,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(summary, style: DeskText.label),
                      const SizedBox(height: 16),
                      for (final line in lines)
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
                          onPressed: onStart,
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
        KeyedSubtree(
          key: ExamDeskIds.banner,
          child: GameHostScope.of(context)
              .banner(context, GameBannerSlot.preGame),
        ),
      ],
    );
  }
}

/// One question: the text, the figure when the item has one, the answer area, and [footer] under it (the feedback).
class DeskQuestionContent extends StatelessWidget {
  const DeskQuestionContent({
    super.key,
    required this.number,
    required this.answer,
    required this.onChanged,
    required this.onTyping,
    required this.onFigure,
    this.reveal = false,
    this.footer,
  });

  /// From 1.
  final int number;
  final DeskAnswer answer;
  final VoidCallback onChanged;
  final ValueChanged<bool> onTyping;
  final void Function(LessonDiagram figure) onFigure;
  final bool reveal;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final item = answer.item;
    final figure = item.figure;
    return SingleChildScrollView(
      key: ExamDeskIds.body,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.type != ItemType.cloze)
                Semantics(
                  container: true,
                  liveRegion: true,
                  label: 'Question $number. ${deskPrompt(item)}',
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
                key: ValueKey('exam_desk.answer.$number'),
                answer: answer,
                enabled: true,
                reveal: reveal,
                onChanged: onChanged,
                onTyping: onTyping,
              ),
              if (footer != null) ...[const SizedBox(height: 16), footer!],
            ],
          ),
        ),
      ),
    );
  }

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
            onTap: () => onFigure(figure),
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
}

/// Diagrams draw with the light ink of the paper, whatever the container's theme.
Widget _paper(Widget child) => Theme(
  data: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: DeskColors.bar)),
  child: child,
);

/// The figure, large, in a dialog.
Future<void> deskEnlarge(BuildContext context, LessonDiagram figure) =>
    showDialog<void>(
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

/// The bottom bar: white, 60 high.
class DeskBottomBar extends StatelessWidget {
  const DeskBottomBar({
    super.key,
    required this.children,
    this.alignment = MainAxisAlignment.spaceBetween,
  });
  final List<Widget> children;
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) => Container(
    key: ExamDeskIds.bottomBar,
    height: 60,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: DeskColors.line)),
    ),
    child: Row(
      mainAxisAlignment: alignment,
      children: [
        for (final b in children) Flexible(child: FittedBox(child: b)),
      ],
    ),
  );
}

/// The score line and every question with the answer given, the right answer and the explanation. With [onBack] the
/// bar has a back arrow (to the shared results); without it the bar has Leave, and the list ends with Done.
class DeskReview extends StatelessWidget {
  const DeskReview({
    super.key,
    required this.results,
    required this.onDone,
    this.onBack,
    this.note,
  });
  final List<DeskResult> results;
  final VoidCallback onDone;
  final VoidCallback? onBack;

  /// A line above the list ("Time is up.", "You completed it!").
  final Widget? note;

  @override
  Widget build(BuildContext context) {
    final total = results.length;
    final score = results.where((r) => r.correct).length;
    final pct = total == 0 ? 0 : (score * 100 / total).round();
    final done = onBack == null;
    final head = note == null ? 0 : 1;
    return Column(
      children: [
        Container(
          color: DeskColors.bar,
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          child: Row(
            children: [
              if (onBack != null)
                IconButton(
                  key: ExamDeskIds.reviewBack,
                  tooltip: 'Back to the results',
                  color: Colors.white,
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back),
                )
              else
                deskCloseButton(onDone, color: Colors.white),
              Expanded(
                child: Text(
                  'You got $score of $total right ($pct%)',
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
            itemCount: head + results.length + (done ? 1 : 0),
            itemBuilder: (context, n) {
              if (n < head) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Center(child: note),
                );
              }
              final i = n - head;
              if (i == results.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Center(
                    child: FilledButton(
                      key: ExamDeskIds.done,
                      style: FilledButton.styleFrom(
                        backgroundColor: DeskColors.bar,
                        minimumSize: const Size(200, 48),
                      ),
                      onPressed: onDone,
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
                  child: _card(results[i]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _card(DeskResult r) {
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
