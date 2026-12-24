/// The remote walk: a TV app opened and played in a test with nothing but the keys of a TV remote, at the size of a TV. It finds what a
/// player on the sofa would hit: a button the arrows cannot reach, a screen that does not fit, a game with no way out.
///
/// With the environment variable `TV_SHOTS` set to a folder, every screen it passes is saved there as a picture.
library;

import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../src/tv_play.dart';
import '../tv_container.dart';

/// A TV app in a test, and a remote to use it with.
class TvWalk {
  TvWalk(this.tester, this.config);
  final WidgetTester tester;
  final TvAppConfig config;
  late ProfileStore profile;

  /// How often Back was pressed on the first page (the app would close).
  int exits = 0;
  int _shot = 0;
  static final _picture = GlobalKey();

  static const ok = LogicalKeyboardKey.select;
  static const back = LogicalKeyboardKey.goBack;
  static const arrows = [
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
  ];

  /// Opens the app as a TV shows it: 1920 x 1080 at two pixels per point. [year]: the school year already chosen.
  Future<void> open({int? year}) async {
    await _fonts();
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    _silence();
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    profile = ProfileStore(await SharedPreferences.getInstance());
    // Sound is off: a test has no sound device, and a player that thinks it plays leaves a frame callback behind.
    await profile.update((d) => d.copyWith(year: year, soundOn: false));
    await tester.pumpWidget(
      RepaintBoundary(
        key: _picture,
        child: TvApp(
          config: config,
          services: Services(profile: profile),
          content: TvContent(loader: _file),
          onExit: () async => exits++,
        ),
      ),
    );
    await wait();
  }

  /// Takes the app down, so no timer of a game outlives the test.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    RemoteControl.on = false;
  }

  static Future<Uint8List?> _file(String path) async {
    final f = File(path);
    return f.existsSync() ? f.readAsBytesSync() : null;
  }

  /// There is no sound device in a test: the player's calls get an empty answer.
  void _silence() {
    final messenger = tester.binding.defaultBinaryMessenger;
    final done = const StandardMethodCodec().encodeSuccessEnvelope(null);
    messenger.allMessagesHandler = (channel, handler, message) =>
        channel.startsWith('xyz.luan/audioplayers')
        ? Future.value(done)
        : handler?.call(message);
    addTearDown(() => messenger.allMessagesHandler = null);
  }

  /// The real font: the test font is far wider, and would report text that fits on a TV as too long.
  static Future<void> _fonts() async {
    final root = Platform.environment['FLUTTER_ROOT'];
    final dir = Directory('$root/bin/cache/artifacts/material_fonts');
    if (root == null || !dir.existsSync()) return;
    ByteData read(String name) =>
        File('${dir.path}/$name').readAsBytesSync().buffer.asByteData();
    final text = FontLoader('Roboto');
    for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
      text.addFont(Future.value(read('Roboto-$w.ttf')));
    }
    await text.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(Future.value(read('MaterialIcons-Regular.otf')));
    await icons.load();
  }

  /// Lets [ms] pass, a frame at a time, and fails on anything that went wrong meanwhile.
  Future<void> wait([int ms = 600]) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final e = tester.takeException();
    if (e != null) fail('$e\n  on the screen with: ${words()}');
  }

  Future<void> press(LogicalKeyboardKey key, {int then = 300}) async {
    await tester.sendKeyEvent(
      key,
      platform: 'android',
      // The test framework knows no such key on a keyboard; the app looks at the logical key only.
      physicalKey: key == back ? PhysicalKeyboardKey.f12 : null,
    );
    await wait(then);
  }

  /// The words on the screen now, for messages.
  String words() => [
    for (final e in find.byType(Text).hitTestable().evaluate())
      (e.widget as Text).data ??
          (e.widget as Text).textSpan?.toPlainText() ??
          '',
  ].where((s) => s.trim().isNotEmpty).take(30).join(' | ');

  BuildContext? get _focus => FocusManager.instance.primaryFocus?.context;

  bool _isOn(Finder target) {
    final at = _focus;
    if (at == null) return false;
    final wanted = target.evaluate().toSet();
    if (wanted.contains(at)) return true;
    var found = false;
    at.visitAncestorElements((e) {
      found = wanted.contains(e);
      return !found;
    });
    return found;
  }

  /// Moves to [target] with the arrows, the way a person would: towards it. Fails when it cannot be reached.
  Future<void> moveTo(Finder target) async {
    expect(target, findsWidgets, reason: 'on: ${words()}');
    final tried = <String>{};
    for (var i = 0; i < 80; i++) {
      if (_isOn(target)) return;
      final from = FocusManager.instance.primaryFocus!.rect;
      final to = tester.getRect(target.first);
      final d = to.center - from.center;
      final down = d.dy > 0
          ? LogicalKeyboardKey.arrowDown
          : LogicalKeyboardKey.arrowUp;
      final across = d.dx > 0
          ? LogicalKeyboardKey.arrowRight
          : LogicalKeyboardKey.arrowLeft;
      final sameRow = from.top < to.bottom - 4 && to.top < from.bottom - 4;
      // Straight at it first, then the other way, then anything.
      for (final key in {
        if (sameRow) across else down,
        across,
        down,
        ...arrows,
      }) {
        final step =
            '${identityHashCode(FocusManager.instance.primaryFocus)} ${key.keyLabel}';
        if (!tried.add(step)) continue;
        await press(key, then: 200);
        break;
      }
    }
    fail('The arrows do not reach $target\n  on: ${words()}');
  }

  /// Moves to [target] and presses OK.
  Future<void> choose(Finder target, {int then = 700}) async {
    await moveTo(target);
    await press(ok, then: then);
  }

  /// Saves the screen as a picture (only with `TV_SHOTS`).
  Future<void> shot(String name) async {
    final dir = Platform.environment['TV_SHOTS'];
    if (dir == null) return;
    final box =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 1);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final n = '${_shot++}'.padLeft(2, '0');
      File('$dir/${config.title.replaceAll(' ', '_')}-$name-$n.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  static final _menus = [
    TvIds.home,
    TvIds.activityScreen,
    TvIds.subjectScreen,
    TvIds.yearsScreen,
    TvIds.settingsScreen,
  ];

  /// True when a menu of the shell is on top (not a game).
  bool get inMenus =>
      _menus.any((k) => find.byKey(k).hitTestable().evaluate().isNotEmpty) &&
      find.byType(GamePage).evaluate().isEmpty;

  /// Plays with [presses] keys pressed at random (the same ones every time), then leaves with Back alone.
  Future<void> play(String name, {int presses = 60, int seed = 7}) async {
    expect(inMenus, isFalse, reason: '$name did not open; on: ${words()}');
    await shot('$name-open');
    await press(ok, then: 1500); // starts
    await shot('$name-start');
    final random = Random(seed);
    for (var i = 0; i < presses; i++) {
      final key = random.nextInt(5) < 2 ? ok : arrows[random.nextInt(4)];
      await press(key, then: 100 + random.nextInt(4) * 100);
      expect(_focus, isNotNull, reason: '$name lost the keys after $i presses');
      if (inMenus) return; // a round can end and OK on its last screen leaves
      if (i == 25 || i == presses - 1) await shot('$name-play$i');
    }
    await leave(name);
  }

  /// Leaves a game: Back, and "Leave" in the menu that opens.
  Future<void> leave(String name) async {
    for (var i = 0; i < 8; i++) {
      if (inMenus) return;
      final out = find
          .byWidgetPredicate(
            (w) =>
                w is Text &&
                RegExp(r'^(Leave|Exit|Quit|Home)\b').hasMatch(w.data ?? ''),
          )
          .hitTestable();
      if (out.evaluate().isNotEmpty) {
        await shot('$name-leave');
        final button = find.ancestor(
          of: out.last,
          matching: find.byWidgetPredicate(
            (w) => w is ButtonStyleButton || w is InkWell,
          ),
        );
        if (RemoteControl.buttonsActive && button.evaluate().isNotEmpty) {
          await choose(button.first);
        } else {
          // A game that moves its own highlight (Block Fall, Block Puzzle, Wingy): the way out is the last choice.
          for (var n = 0; n < 12; n++) {
            await press(TvWalk.arrows[1], then: 100);
          }
          await press(ok, then: 1200);
        }
      } else {
        await press(back, then: 700);
      }
    }
    fail('$name: no way out with Back and OK\n  on: ${words()}');
  }
}

/// Tests a whole TV app: the menus, the settings, and every game it lists.
void testTvApp(TvAppConfig config) {
  final years = config.years;

  testWidgets('the menus work with a remote alone', (tester) async {
    final tv = TvWalk(tester, config);
    await tv.open();
    if (years != null) {
      await tv.shot('years');
      await tv.choose(find.byKey(TvIds.year(years.last)));
      expect(tv.profile.data.year, years.last);
    }
    expect(find.byKey(TvIds.home), findsOneWidget);
    await tv.shot('home');
    await tv.choose(find.byKey(TvIds.settings));
    await tv.shot('settings');
    final sound = tv.profile.data.soundOn;
    await tv.choose(find.byKey(TvIds.setting('sound')));
    expect(tv.profile.data.soundOn, !sound);
    await tv.moveTo(find.byKey(TvIds.setting('voice')));
    await tv.press(TvWalk.back, then: 1000);
    expect(find.byKey(TvIds.settingsScreen), findsNothing);
    expect(tv.exits, 0);
    await tv.press(TvWalk.back, then: 1000);
    expect(tv.exits, 1, reason: 'Back on the first page closes the app');
    await tv.close();
  });

  if (years == null) {
    final single = config.games.entries.length == 1;
    for (final e in config.games.entries) {
      testWidgets('${e.game.id}: opens, plays and closes with a remote alone', (
        tester,
      ) async {
        final tv = TvWalk(tester, config);
        await tv.open();
        await tv.choose(
          find.byKey(single ? TvIds.play : TvIds.game(e.game.id)),
        );
        await tv.play(e.game.id);
        await tv.close();
      });
    }
    return;
  }

  for (var y = years.first; y <= years.last; y++) {
    testWidgets(
      '${yearName(y)}: every subject, a topic, its lesson and all its games',
      (tester) async {
        final tv = TvWalk(tester, config);
        await tv.open(year: y);
        final data = await TvContent(loader: TvWalk._file).year(y);
        expect(data.subjects, isNotEmpty);
        final played = <String>{};
        var lessons = 0;
        for (final s in data.subjects) {
          await tv.choose(find.byKey(TvIds.subject(s)));
          await tv.shot('$y-$s');
          final topics = data.topicsOf(s, tv.profile.progress, 0);
          // The last topic: the arrows and the scrolling must get that far.
          await tv.choose(find.byKey(TvIds.topic(topics.last.topic)));
          await tv.shot('$y-$s-topic');
          final lesson = find.byKey(TvIds.lesson);
          if (lesson.evaluate().isNotEmpty) {
            await tv.choose(lesson);
            await tv.shot('$y-$s-lesson');
            for (
              var i = 0;
              i < 60 && find.byKey(LessonIds.tryIt).evaluate().isEmpty;
              i++
            ) {
              await tv.press(TvWalk.ok, then: 250);
              if (i == 3) await tv.shot('$y-$s-lesson');
            }
            expect(find.byKey(LessonIds.tryIt), findsOneWidget);
            await tv.press(TvWalk.back, then: 1000);
            expect(find.byKey(TvIds.activityScreen), findsOneWidget);
          }
          await tv.press(TvWalk.back, then: 1000);
          await tv.choose(find.byKey(TvIds.mixed));
          for (final e in config.games.entries) {
            final tile = find.byKey(TvIds.game(e.game.id));
            if (tile.evaluate().isEmpty || !played.add(e.game.id)) continue;
            await tv.choose(tile);
            await tv.play('$y-${e.game.id}', presses: 30, seed: y);
          }
          await tv.press(TvWalk.back, then: 1000);
          await tv.press(TvWalk.back, then: 1000);
          expect(find.byKey(TvIds.home), findsOneWidget);
        }
        final expected = {
          for (final e in config.games.entries)
            if (y >= e.minYear && y <= e.maxYear) e.game.id,
        };
        debugPrint(
          '${yearName(y)}: played ${played.length} of ${expected.length} games; '
          'not enough questions for ${expected.difference(played)}; $lessons lessons read',
        );
        await tv.close();
      },
    );
  }
}
