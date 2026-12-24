import 'package:block_puzzle_tv/app.dart';
import 'package:block_puzzle_tv/profile.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_block_puzzle/block_puzzle.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tv_shell/tv_shell.dart';

void main() {
  testWidgets('home to game and back with the remote only', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final storage = await TvStorage.open('t');
    // Sound off: tests have no audio plugin.
    await storage.write(
      const SaveData(soundOn: false, voiceOn: false, ambience: 'off').toJson(),
    );
    final profile = TvProfile(storage)..load();
    await t.pumpWidget(BlockPuzzleTvApp(profile: profile, page: PageBridge()));
    Future<void> press(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await press(LogicalKeyboardKey.select);
    expect(find.byKey(TestIds.gameWidget), findsOneWidget);
    expect(t.takeException(), isNull);
    await press(LogicalKeyboardKey.escape); // pause: nothing in hand
    for (var i = 0; i < 7; i++) {
      await press(LogicalKeyboardKey.arrowDown);
    }
    await press(LogicalKeyboardKey.select); // Exit
    expect(find.byKey(TvIds.play), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
