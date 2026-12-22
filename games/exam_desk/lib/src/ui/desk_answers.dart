import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:game_core/engine/engine.dart';

import '../exam_desk_ids.dart';
import '../rules/exam_desk_rules.dart';
import 'desk_style.dart';

/// The answer area of one question, by item type (docs/SPEC.md, Answer styles). Give it a key per question so
/// its text boxes and selections start afresh on each question.
class DeskAnswerView extends StatefulWidget {
  const DeskAnswerView({
    super.key,
    required this.answer,
    required this.enabled,
    required this.onChanged,
    required this.onTyping,
    this.reveal = false,
  });

  /// Practice and Revise after Submit: the student's picks are marked right or wrong and the right answer is shown.
  /// Nothing can change.
  final bool reveal;

  final DeskAnswer answer;

  /// False when the question is locked or the test is over: everything shows, nothing changes.
  final bool enabled;

  /// The answer changed (the navigator state may change with it).
  final VoidCallback onChanged;

  /// A text box is about to take the keyboard (true) or gave it up (false).
  final ValueChanged<bool> onTyping;

  @override
  State<DeskAnswerView> createState() => _DeskAnswerViewState();
}

class _DeskAnswerViewState extends State<DeskAnswerView> {
  late final TextEditingController _numeric = TextEditingController(
    text: widget.answer.text,
  );
  final Map<String, TextEditingController> _gapText = {};
  int? _selStep;
  int? _selLeft;
  int? _selRight;

  DeskAnswer get _a => widget.answer;
  bool get _enabled => widget.enabled && !widget.reveal;
  ContentItem get _item => _a.item;

  @override
  void dispose() {
    _numeric.dispose();
    for (final c in _gapText.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// The tick or cross of a marked part.
  static Widget _mark(bool right, {double size = 20}) => Icon(
    right ? Icons.check_circle : Icons.cancel,
    size: size,
    color: right ? DeskColors.right : DeskColors.wrong,
  );

  static Color _markColor(bool right) =>
      right ? DeskColors.right : DeskColors.wrong;

  void _changed(VoidCallback f) {
    if (!_enabled) return;
    setState(f);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return switch (_item.type) {
      ItemType.mcq => _mcq(),
      ItemType.numeric => _numericBox(),
      ItemType.cloze => _cloze(),
      ItemType.category => _category(),
      ItemType.series => _series(),
      ItemType.pairs => _pairs(),
      ItemType.word => const Text(
        'This question cannot be shown here.',
        style: DeskText.small,
      ),
    };
  }

  // ---- text boxes ----

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required double width,
    required ValueChanged<String> onChanged,
    TextInputType type = TextInputType.text,
    List<TextInputFormatter>? formatters,
    String? label,
  }) {
    final box = SizedBox(
      width: width,
      child: TextField(
        key: key,
        controller: controller,
        enabled: _enabled,
        keyboardType: type,
        inputFormatters: formatters,
        style: DeskText.answer,
        textInputAction: TextInputAction.done,
        onChanged: (v) {
          onChanged(v);
          widget.onChanged();
        },
        onSubmitted: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: DeskColors.card,
          hintText: label,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          border: const OutlineInputBorder(),
        ),
      ),
    );
    if (!_enabled) return box;
    // The game's keys step aside while a box is used (they would eat letters and digits).
    return Listener(
      onPointerDown: (_) => widget.onTyping(true),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: widget.onTyping,
        child: box,
      ),
    );
  }

  // ---- mcq ----

  Widget _mcq() {
    final opts = mcqOptions(_item);
    final two = deskTwoAnswers(_item);
    final short = opts.every((o) => textLength(o) <= 14);
    Widget option(int i) {
      final on = _a.picked.contains(i);
      final right = mcqCorrectIndexes(_item).contains(i);
      // Revealed: the right options and the wrong picks are marked.
      final marked = widget.reveal && (right || on);
      final icon = two
          ? (on ? Icons.check_box : Icons.check_box_outline_blank)
          : (on ? Icons.radio_button_checked : Icons.radio_button_unchecked);
      return Semantics(
        key: ExamDeskIds.option(i),
        button: true,
        checked: on,
        inMutuallyExclusiveGroup: !two,
        label: !marked
            ? opts[i]
            : right
            ? '${opts[i]}, right answer'
            : '${opts[i]}, your answer, not right',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: _enabled
              ? () => _changed(() {
                  if (!_a.pick(i)) {
                    ScaffoldMessenger.maybeOf(context)
                      ?..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text('Untick one answer first.'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                  }
                })
              : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: marked
                ? deskBox(border: _markColor(right), width: 2.5)
                : deskBox(selected: on),
            child: Row(
              mainAxisSize: short ? MainAxisSize.min : MainAxisSize.max,
              children: [
                Icon(
                  icon,
                  color: on ? DeskColors.select : DeskColors.muted,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Flexible(child: Text(opts[i], style: DeskText.answer)),
                if (marked) ...[const SizedBox(width: 10), _mark(right)],
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (two)
          const Padding(
            key: ExamDeskIds.twoNote,
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Select two answers.', style: DeskText.label),
          ),
        if (short)
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [for (var i = 0; i < opts.length; i++) option(i)],
          )
        else
          for (var i = 0; i < opts.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: option(i),
            ),
      ],
    );
  }

  // ---- numeric ----

  Widget _numericBox() {
    final unit = numericUnit(_item);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 6,
      children: [
        _field(
          key: ExamDeskIds.numericField,
          controller: _numeric,
          width: 180,
          type: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          formatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\- −]')),
          ],
          onChanged: (v) => _a.text = v,
        ),
        if (unit != null) Text(unit, style: DeskText.answer),
        if (widget.reveal) _mark(_a.correct, size: 26),
      ],
    );
  }

  // ---- cloze ----

  Widget _cloze() {
    final choices = clozeChoices(_item);
    final parts = clozeParts(_item);
    final children = <Widget>[];
    for (final p in parts) {
      if (p.gap == null) {
        for (final w in p.text.split(RegExp(r'(?<= )'))) {
          if (w.isEmpty) continue;
          children.add(Text(w, style: DeskText.question));
        }
        continue;
      }
      final g = p.gap!;
      final list = choices?[g];
      if (widget.reveal) {
        final given = (_a.gaps[g] ?? '').trim();
        final right = clozeFormMatches(
          given,
          clozeAccepted(_item)[g] ?? const [],
        );
        children.add(
          Container(
            key: ExamDeskIds.clozeGap(g),
            margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: deskBox(border: _markColor(right), width: 2.5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    given.isEmpty ? '____' : given,
                    style: DeskText.answer,
                  ),
                ),
                const SizedBox(width: 6),
                _mark(right),
              ],
            ),
          ),
        );
      } else if (list != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: deskBox(selected: _a.gaps[g] != null),
              child: DropdownButton<String>(
                key: ExamDeskIds.clozeGap(g),
                value: _a.gaps[g],
                hint: const Text('Select', style: DeskText.small),
                underline: const SizedBox.shrink(),
                style: DeskText.answer,
                onChanged: _enabled
                    ? (v) => _changed(() {
                        if (v != null) _a.gaps[g] = v;
                      })
                    : null,
                items: [
                  for (var i = 0; i < list.length; i++)
                    DropdownMenuItem(
                      value: list[i],
                      child: Text(list[i], key: ExamDeskIds.clozeChoice(g, i)),
                    ),
                ],
              ),
            ),
          ),
        );
      } else {
        final c = _gapText.putIfAbsent(
          g,
          () => TextEditingController(text: _a.gaps[g] ?? ''),
        );
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: _field(
              key: ExamDeskIds.clozeGap(g),
              controller: c,
              width: 140,
              label: 'Gap $g',
              onChanged: (v) => _a.gaps[g] = v,
            ),
          ),
        );
      }
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: deskBox(),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 6,
        children: children,
      ),
    );
  }

  // ---- category ----

  Widget _category() {
    final cats = categoryNames(_item);
    final rows = categoryRows(_item);
    return Container(
      decoration: deskBox(),
      clipBehavior: Clip.antiAlias,
      child: Table(
        border: const TableBorder.symmetric(
          inside: BorderSide(color: DeskColors.line),
        ),
        columnWidths: {
          0: const FlexColumnWidth(2),
          for (var c = 1; c <= cats.length; c++) c: const FlexColumnWidth(1),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            decoration: const BoxDecoration(color: DeskColors.selectSoft),
            children: [
              const SizedBox(height: 40),
              for (final c in cats)
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    c,
                    textAlign: TextAlign.center,
                    style: DeskText.label,
                  ),
                ),
            ],
          ),
          for (var r = 0; r < rows.length; r++)
            TableRow(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(rows[r].$1, style: DeskText.answer),
                ),
                for (var c = 0; c < cats.length; c++)
                  Semantics(
                    key: ExamDeskIds.categoryCell(r, c),
                    button: true,
                    checked: _a.rows[r] == cats[c],
                    inMutuallyExclusiveGroup: true,
                    label: !widget.reveal
                        ? '${rows[r].$1}: ${cats[c]}'
                        : '${rows[r].$1}: ${cats[c]}'
                              '${rows[r].$2 == cats[c] ? ', right answer' : (_a.rows[r] == cats[c] ? ', your answer, not right' : '')}',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: _enabled
                          ? () => _changed(() => _a.rows[r] = cats[c])
                          : null,
                      child: SizedBox(
                        height: 48,
                        child:
                            widget.reveal &&
                                (rows[r].$2 == cats[c] || _a.rows[r] == cats[c])
                            ? _mark(rows[r].$2 == cats[c], size: 26)
                            : Icon(
                                _a.rows[r] == cats[c]
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: _a.rows[r] == cats[c]
                                    ? DeskColors.select
                                    : DeskColors.muted,
                              ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  // ---- series ----

  Widget _stepCard(int step, {required bool inSlot}) {
    final text = seriesSteps(_item)[step];
    final sel = _selStep == step;
    final card = Container(
      constraints: const BoxConstraints(minHeight: 44, minWidth: 60),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: deskBox(
        selected: sel,
        fill: sel ? DeskColors.selectSoft : const Color(0xFFFFFBEA),
        border: sel ? DeskColors.select : const Color(0xFFC9B46A),
      ),
      child: Row(
        mainAxisSize: inSlot ? MainAxisSize.max : MainAxisSize.min,
        children: [
          const Icon(Icons.drag_indicator, size: 18, color: DeskColors.muted),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: DeskText.answer)),
        ],
      ),
    );
    final tappable = Semantics(
      key: ExamDeskIds.seriesCard(step),
      button: true,
      selected: sel,
      label: text,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: _enabled
            ? () => setState(() => _selStep = sel ? null : step)
            : null,
        child: card,
      ),
    );
    if (!_enabled) return tappable;
    return Draggable<int>(
      data: step,
      feedback: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Opacity(opacity: .9, child: card),
        ),
      ),
      childWhenDragging: Opacity(opacity: .35, child: card),
      onDragStarted: () => setState(() => _selStep = null),
      child: tappable,
    );
  }

  Widget _series() {
    final n = _a.slots.length;
    final tray = _a.inTray;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.reveal) ...[
          const Text(
            'Drag each card to its place, or tap a card and then a place.',
            style: DeskText.small,
          ),
          const SizedBox(height: 8),
        ],
        if (!widget.reveal)
          DragTarget<int>(
            onWillAcceptWithDetails: (_) => _enabled,
            onAcceptWithDetails: (d) => _changed(() {
              final at = _a.slots.indexOf(d.data);
              if (at >= 0) _a.clearSlot(at);
            }),
            builder: (context, cand, _) => GestureDetector(
              onTap: () {
                if (!_enabled) return;
                // A card picked from a place goes back to the tray.
                final s = _selStep;
                if (s == null) return;
                final at = _a.slots.indexOf(s);
                _changed(() {
                  if (at >= 0) _a.clearSlot(at);
                  _selStep = null;
                });
              },
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.all(10),
                decoration: deskBox(
                  fill: cand.isNotEmpty
                      ? DeskColors.selectSoft
                      : const Color(0xFFE6E9EE),
                ),
                child: tray.isEmpty
                    ? const Center(
                        child: Text(
                          'All cards are placed.',
                          style: DeskText.small,
                        ),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in tray) _stepCard(s, inSlot: false),
                        ],
                      ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        for (var i = 0; i < n; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    i == 0 ? '1 first' : (i == n - 1 ? '$n last' : '${i + 1}'),
                    style: DeskText.label,
                  ),
                ),
                Expanded(child: _slot(i)),
                if (widget.reveal) ...[
                  const SizedBox(width: 8),
                  _mark(_a.slots[i] == i),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _slot(int i) {
    final step = _a.slots[i];
    return DragTarget<int>(
      onWillAcceptWithDetails: (_) => _enabled,
      onAcceptWithDetails: (d) => _changed(() => _a.place(d.data, i)),
      builder: (context, cand, _) {
        final hover = cand.isNotEmpty;
        return Semantics(
          key: ExamDeskIds.seriesSlot(i),
          button: true,
          label: 'Place ${i + 1}${step == null ? ', empty' : ''}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _enabled
                ? () {
                    final s = _selStep;
                    if (s != null) {
                      _changed(() {
                        _a.place(s, i);
                        _selStep = null;
                      });
                    } else if (step != null) {
                      setState(() => _selStep = step);
                    }
                  }
                : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.all(4),
              decoration: deskBox(
                selected: hover || (_selStep != null && step == null),
                fill: hover ? DeskColors.selectSoft : DeskColors.card,
                border: widget.reveal ? _markColor(step == i) : null,
                width: widget.reveal ? 2.5 : 1.5,
              ),
              child: step == null
                  ? const Center(
                      child: Text('Place a card here', style: DeskText.small),
                    )
                  : _stepCard(step, inSlot: true),
            ),
          ),
        );
      },
    );
  }

  // ---- pairs ----

  Widget _pairs() {
    final pairs = pairsOf(_item);
    final joinedTo = {for (final e in _a.links.entries) e.value: e.key};
    Widget badge(int left) => Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DeskColors.links[left % DeskColors.links.length],
        shape: BoxShape.circle,
      ),
      child: Text(
        '${left + 1}',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
    Widget tile({
      required Key key,
      required String text,
      required bool selected,
      required int? linkedLeft,
      required VoidCallback onTap,
      required int? number,
      bool? right,
    }) {
      final color = right != null
          ? _markColor(right)
          : linkedLeft == null
          ? null
          : DeskColors.links[linkedLeft % DeskColors.links.length];
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          key: key,
          button: true,
          selected: selected,
          label:
              (linkedLeft == null
                  ? text
                  : '$text, joined to ${linkedLeft + 1}') +
              (right == null ? '' : (right ? ', right' : ', not right')),
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: _enabled ? onTap : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: deskBox(
                selected: selected,
                border: selected ? null : color,
                width: color == null ? 1.5 : 2.5,
              ),
              child: Row(
                children: [
                  if (number != null) ...[
                    Opacity(
                      opacity: linkedLeft == null ? .4 : 1,
                      child: badge(number),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(child: Text(text, style: DeskText.answer)),
                  if (right != null) ...[
                    const SizedBox(width: 4),
                    _mark(right),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    void tapLeft(int i) {
      final r = _selRight;
      if (r != null) {
        _changed(() {
          _a.link(i, r);
          _selRight = null;
        });
        return;
      }
      setState(() => _selLeft = _selLeft == i ? null : i);
    }

    void tapRight(int j) {
      final l = _selLeft;
      if (l != null) {
        _changed(() {
          if (_a.links[l] == j) {
            _a.unlink(l); // the same pair again: undo it
          } else {
            _a.link(l, j);
          }
          _selLeft = null;
        });
        return;
      }
      setState(() => _selRight = _selRight == j ? null : j);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.reveal) ...[
          const Text(
            'Tap an item on the left, then its match on the right. Tap the same pair again to undo it.',
            style: DeskText.small,
          ),
          const SizedBox(height: 8),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  for (var i = 0; i < pairs.length; i++)
                    tile(
                      key: ExamDeskIds.pairLeft(i),
                      text: pairs[i].$1,
                      selected: _selLeft == i,
                      linkedLeft: _a.links.containsKey(i) ? i : null,
                      onTap: () => tapLeft(i),
                      number: i,
                      right: widget.reveal ? _a.links[i] == i : null,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                children: [
                  for (final j in _a.rightOrder)
                    tile(
                      key: ExamDeskIds.pairRight(j),
                      text: pairs[j].$2,
                      selected: _selRight == j,
                      linkedLeft: joinedTo[j],
                      onTap: () => tapRight(j),
                      number: joinedTo[j],
                      right: widget.reveal ? joinedTo[j] == j : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
