import 'package:blockfall_tv/app.dart';
import 'package:blockfall_tv/profile.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_blockfall/blockfall.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tv_shell/tv_shell.dart';

void main() {
  testWidgets('home to game and back with the remote only', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final profile = TvProfile(await TvStorage.open('t'));
    // Sound off: tests have no audio plugin.
    final storage = await TvStorage.open('t');
    await storage.write(
      const SaveData(soundOn: false, voiceOn: false, ambience: 'off').toJson(),
    );
    profile.load();
    await t.pumpWidget(BlockfallTvApp(profile: profile, page: PageBridge()));
    Future<void> press(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await press(LogicalKeyboardKey.select);
    expect(find.byKey(TestIds.gameWell), findsOneWidget);
    await press(LogicalKeyboardKey.select); // drop
    await press(LogicalKeyboardKey.escape); // pause
    for (var i = 0; i < 6; i++) {
      await press(LogicalKeyboardKey.arrowDown);
    }
    await press(LogicalKeyboardKey.select); // Exit
    expect(find.byKey(TvIds.play), findsOneWidget);
    expect(find.text('Continue your game'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
