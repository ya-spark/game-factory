import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart';
import 'package:game_core/kit/kit.dart';

const _p = NextTopicProposal(
  step: AutoStep('k', Difficulty.hard),
  activityTitle: 'Fractions',
  gameId: 'g',
  gameTitle: 'G',
);

Widget _host(Widget child, {Size size = const Size(1000, 800)}) => MediaQuery(
  data: MediaQueryData(size: size),
  child: MaterialApp(
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('Enter is Go now, S stops, after Stop Esc closes', (t) async {
    var go = 0, stop = 0, close = 0;
    await t.pumpWidget(
      _host(
        NextTopicCard(
          proposal: _p,
          onGo: () => go++,
          onStop: () => stop++,
          onClose: () => close++,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Go now (Enter)'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.keyS);
    await t.pump();
    expect((go, stop), (0, 1));
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump();
    expect(close, 1);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    expect(go, 1);
  });

  testWidgets('keys are ignored in the first half second', (t) async {
    var go = 0;
    await t.pumpWidget(_host(NextTopicCard(proposal: _p, onGo: () => go++)));
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(go, 0);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a phone shows no key tips', (t) async {
    await t.pumpWidget(
      _host(
        NextTopicCard(proposal: _p, onGo: () {}),
        size: const Size(390, 844),
      ),
    );
    expect(find.text('Go now'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('nothing left anywhere: no countdown, only the close button', (
    t,
  ) async {
    var close = 0;
    await t.pumpWidget(
      _host(
        NextTopicCard(
          proposal: const NextTopicProposal(gameDone: true),
          onGo: () => fail('nothing to go to'),
          onClose: () => close++,
        ),
      ),
    );
    await t.pump(const Duration(seconds: 7));
    expect(find.byKey(NextTopicIds.allDone), findsOneWidget);
    expect(find.byKey(NextTopicIds.go), findsNothing);
    await t.tap(find.byKey(NextTopicIds.close));
    expect(close, 1);
  });
}
