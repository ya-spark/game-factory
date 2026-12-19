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

  // ---- "no action always leads to the next round" (owner, 19 Dec 2026) ----------------------------------------

  testWidgets(
    'with no action the countdown is exactly 5 seconds and goes on once',
    (t) async {
      var go = 0;
      await t.pumpWidget(_host(NextTopicCard(proposal: _p, onGo: () => go++)));
      expect(kNextTopicSeconds, 5);
      expect(find.text('Starting in 5'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 4900));
      expect(go, 0);
      expect(find.text('Starting in 1'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 200));
      expect(go, 1);
      await t.pump(const Duration(seconds: 30));
      expect(go, 1);
    },
  );

  testWidgets(
    'a long gap in the ticks (a background tab) still ends at 5 seconds, once',
    (t) async {
      var go = 0;
      await t.pumpWidget(_host(NextTopicCard(proposal: _p, onGo: () => go++)));
      // one big jump, as when the browser freezes the timers of a hidden tab and runs them late
      await t.pump(const Duration(seconds: 61));
      expect(go, 1);
    },
  );

  testWidgets(
    'Go now then the end of the old countdown, or Enter after the end, never goes twice',
    (t) async {
      var go = 0;
      await t.pumpWidget(_host(NextTopicCard(proposal: _p, onGo: () => go++)));
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byKey(NextTopicIds.go));
      expect(go, 1);
      await t.pump(const Duration(seconds: 10));
      expect(go, 1);

      go = 0;
      await t.pumpWidget(
        _host(
          NextTopicCard(key: const Key('b'), proposal: _p, onGo: () => go++),
        ),
      );
      await t.pump(const Duration(seconds: 6));
      expect(go, 1);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.tap(find.byKey(NextTopicIds.go));
      expect(
        go,
        1,
        reason: 'the countdown already went on; the same card never goes a second time',
      );
    },
  );

  testWidgets(
    'Stop is the only thing that cancels the countdown; Go now still works after it',
    (t) async {
      var go = 0, stop = 0;
      await t.pumpWidget(
        _host(
          NextTopicCard(proposal: _p, onGo: () => go++, onStop: () => stop++),
        ),
      );
      await t.pump(const Duration(seconds: 2));
      await t.tap(find.byKey(NextTopicIds.stop));
      await t.pump(const Duration(seconds: 30));
      expect((go, stop), (0, 1));
      await t.tap(find.byKey(NextTopicIds.go));
      expect(go, 1);
    },
  );

  testWidgets(
    'the parent rebuilding (new callbacks, same proposal) neither restarts nor stops the countdown',
    (t) async {
      var a = 0, b = 0;
      await t.pumpWidget(_host(NextTopicCard(proposal: _p, onGo: () => a++)));
      await t.pump(const Duration(seconds: 3));
      await t.pumpWidget(_host(NextTopicCard(proposal: _p, onGo: () => b++)));
      expect(
        find.text('Starting in 2'),
        findsOneWidget,
        reason: 'not restarted',
      );
      await t.pump(const Duration(seconds: 2, milliseconds: 100));
      expect((a, b), (0, 1), reason: 'the newest callback runs');
    },
  );

  testWidgets(
    'a proposal that gains a step while the card is on screen starts its countdown',
    (t) async {
      var go = 0;
      const none = NextTopicProposal(gameDone: true);
      await t.pumpWidget(
        _host(NextTopicCard(proposal: none, onGo: () => go++)),
      );
      await t.pump(const Duration(seconds: 2));
      await t.pumpWidget(_host(NextTopicCard(proposal: _p, onGo: () => go++)));
      expect(find.text('Starting in 5'), findsOneWidget);
      await t.pump(const Duration(seconds: 5, milliseconds: 100));
      expect(go, 1);
    },
  );

  testWidgets(
    'a different proposal on the same card starts a fresh 5 seconds',
    (t) async {
      var go = 0;
      const other = NextTopicProposal(
        step: AutoStep('k2', Difficulty.medium),
        activityTitle: 'Decimals',
        gameId: 'g',
        gameTitle: 'G',
      );
      await t.pumpWidget(_host(NextTopicCard(proposal: _p, onGo: () => go++)));
      await t.pump(const Duration(seconds: 3));
      await t.pumpWidget(
        _host(NextTopicCard(proposal: other, onGo: () => go++)),
      );
      expect(find.text('Starting in 5'), findsOneWidget);
      await t.pump(const Duration(seconds: 5, milliseconds: 100));
      expect(go, 1);
    },
  );
}
