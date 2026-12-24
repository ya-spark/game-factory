import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv_shell/tv_shell.dart';

void main() {
  testWidgets('arrows reach every button, Select and Back work', (t) async {
    final picked = <int>[];
    var back = 0;
    await t.pumpWidget(
      TvApp(
        title: 'T',
        home: TvMenu(
          title: 'T',
          columns: 3,
          onBack: () => back++,
          items: [
            for (var i = 0; i < 7; i++)
              TvItem(
                key: Key('i$i'),
                label: 'Game $i',
                onSelect: () => picked.add(i),
              ),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> press(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      await t.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.select);
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.enter);
    await press(LogicalKeyboardKey.escape);
    expect(picked, [4, 6]);
    expect(back, 1);
  });
}
