import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/kit/kit.dart';

void main() {
  testWidgets('the toast shows, hides by itself and does not block the game', (
    t,
  ) async {
    GameToastMessage? m = const GameToastMessage(
      1,
      "Let's try a bit easier",
      duration: Duration(seconds: 2),
    );
    var taps = 0;
    late StateSetter set;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (c, s) {
              set = s;
              return Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      key: const Key('game'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => taps++,
                    ),
                  ),
                  GameToastLayer(
                    message: m,
                    onHidden: (id) => s(() => m = null),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(GameToastIds.toast), findsOneWidget);
    expect(find.text("Let's try a bit easier"), findsOneWidget);
    await t.tapAt(const Offset(200, 100)); // the game area outside the toast
    expect(taps, 1);
    await t.pump(const Duration(seconds: 3));
    expect(find.byKey(GameToastIds.toast), findsNothing);
    set(() {});
  });

  testWidgets('the action runs and hides the toast', (t) async {
    GameToastMessage? m;
    var acted = 0;
    m = GameToastMessage(
      2,
      'Try easy?',
      actionLabel: 'Go to easy',
      onAction: () => acted++,
    );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (c, s) => Stack(
              children: [
                GameToastLayer(message: m, onHidden: (id) => s(() => m = null)),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(GameToastIds.action));
    await t.pump();
    expect(acted, 1);
    expect(find.byKey(GameToastIds.toast), findsNothing);
  });
}
