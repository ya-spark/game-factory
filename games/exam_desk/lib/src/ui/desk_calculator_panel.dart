import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../exam_desk_ids.dart';
import '../rules/desk_calculator.dart';
import 'desk_style.dart';

/// The floating four-function calculator (docs/SPEC.md, Calculator). The keys shrink to fit the height it is
/// given (a phone held sideways), never below 24 px (then the panel scrolls).
class DeskCalculatorPanel extends StatefulWidget {
  const DeskCalculatorPanel({
    super.key,
    required this.calculator,
    required this.onClose,
    required this.maxHeight,
  });
  final DeskCalculator calculator;
  final VoidCallback onClose;
  final double maxHeight;

  @override
  State<DeskCalculatorPanel> createState() => _DeskCalculatorPanelState();
}

class _DeskCalculatorPanelState extends State<DeskCalculatorPanel> {
  DeskCalculator get _c => widget.calculator;

  void _do(VoidCallback f) => setState(f);

  @override
  Widget build(BuildContext context) {
    const header = 34.0, display = 56.0, pad = 8.0, gap = 6.0;
    final keyH =
        ((widget.maxHeight - header - display - 2 * pad - gap / 2) / 5 - gap)
            .clamp(24.0, 46.0);
    Widget key(
      String id,
      String label,
      VoidCallback onTap, {
      int flex = 1,
      Color? color,
      Color? ink,
    }) => Expanded(
      flex: flex,
      child: Padding(
        padding: EdgeInsets.all(gap / 2),
        child: SizedBox(
          height: keyH,
          child: Material(
            color: color ?? DeskColors.card,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              key: ExamDeskIds.calcKey(id),
              borderRadius: BorderRadius.circular(6),
              onTap: () => _do(onTap),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: math.min(20, keyH * .45),
                    fontWeight: FontWeight.w600,
                    color: ink ?? DeskColors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Widget op(CalcOp o, String id) => key(
      id,
      DeskCalculator.symbol(o),
      () => _c.press(o),
      color: const Color(0xFFDDE6F3),
    );
    return MediaQuery.withNoTextScaling(
      child: Material(
        key: ExamDeskIds.calcPanel,
        elevation: 8,
        color: const Color(0xFFE9ECF1),
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 260,
            maxHeight: widget.maxHeight,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(pad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: header,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calculate,
                        size: 18,
                        color: DeskColors.muted,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text('Calculator', style: DeskText.label),
                      ),
                      IconButton(
                        key: ExamDeskIds.calcClose,
                        tooltip: 'Close the calculator',
                        iconSize: 20,
                        visualDensity: VisualDensity.compact,
                        onPressed: widget.onClose,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: display,
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: deskBox(),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _c.pending,
                        style: DeskText.small.copyWith(fontSize: 12, height: 1),
                        maxLines: 1,
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _c.display,
                          key: ExamDeskIds.calcDisplay,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 24,
                            height: 1.1,
                            fontWeight: FontWeight.w600,
                            color: DeskColors.ink,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: gap / 2),
                Row(
                  children: [
                    key('clear', 'C', _c.clear, color: const Color(0xFFF6DCDA)),
                    key('back', '⌫', _c.backspace),
                    key('sign', '+/−', _c.negate),
                    op(CalcOp.divide, 'divide'),
                  ],
                ),
                Row(
                  children: [
                    for (final d in [7, 8, 9])
                      key('$d', '$d', () => _c.digit(d)),
                    op(CalcOp.multiply, 'multiply'),
                  ],
                ),
                Row(
                  children: [
                    for (final d in [4, 5, 6])
                      key('$d', '$d', () => _c.digit(d)),
                    op(CalcOp.subtract, 'subtract'),
                  ],
                ),
                Row(
                  children: [
                    for (final d in [1, 2, 3])
                      key('$d', '$d', () => _c.digit(d)),
                    op(CalcOp.add, 'add'),
                  ],
                ),
                Row(
                  children: [
                    key('0', '0', () => _c.digit(0), flex: 2),
                    key('point', '.', _c.point),
                    key(
                      'equals',
                      '=',
                      _c.equals,
                      color: DeskColors.bar,
                      ink: Colors.white,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
