import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/kit/kit.dart';
import 'package:tv_container/tv_container.dart';

/// The remote's own keys: OK arrives as Enter, Back closes a page and then the app.
void main() {
  testWidgets('OK presses, Back closes a page and then the app', (t) async {
    final navigator = GlobalKey<NavigatorState>();
    var exits = 0, presses = 0;
    final keys = RemoteKeys(navigator, onExit: () async => exits++)..attach();
    addTearDown(() {
      keys.detach();
      RemoteControl.on = false;
    });
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: TextButton(
          autofocus: true,
          onPressed: () {
            presses++;
            navigator.currentState!.push<void>(
              MaterialPageRoute(builder: (_) => const Text('second')),
            );
          },
          child: const Text('first'),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> press(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(
        k,
        platform: 'android',
        physicalKey: k == LogicalKeyboardKey.goBack
            ? PhysicalKeyboardKey.f12
            : null,
      );
      await t.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.select);
    expect(presses, 1);
    expect(find.text('second'), findsOneWidget);
    await press(LogicalKeyboardKey.goBack);
    expect(find.text('second'), findsNothing);
    expect(exits, 0);
    await press(LogicalKeyboardKey.goBack);
    expect(exits, 1);
  });
}
