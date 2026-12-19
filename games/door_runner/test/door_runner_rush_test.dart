import 'dart:math';

import 'package:game_core/engine/engine.dart';
import 'package:game_door_runner/door_runner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _item(int i) => {
  'id': 'q.$i',
  'seq': i,
  'difficulty': 1,
  'type': 'mcq',
  'explanation': 'Explained $i',
  'prompt': 'Question number $i',
  'options': ['Alpha', 'Beta', 'Gamma', 'Delta'],
  'correct': 1,
};

QuizSession _session({int year = 3}) {
  final packs = [
    LoadedPack(
      ContentPack({
        'id': 'q',
        'version': 1,
        'lang': 'en-AU',
        'subject': 'maths',
        'year': year,
        'topic': 't',
        'title': 'q',
        'items': [for (var i = 1; i <= 4; i++) _item(i)],
      }),
    ),
  ];
  return QuizSession(
    items: ReleaseEngine.ordered(packs, 'maths', year),
    progress: const ChildProgress(),
    packs: packs,
    rewardsConfig: const RewardsConfig(),
    today: 100,
  );
}

Widget _app(
  Widget child, {
  double scale = 1,
  bool reduce = false,
  Size size = const Size(420, 900),
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  home: MediaQuery(
    data: MediaQueryData(
      textScaler: TextScaler.linear(scale),
      disableAnimations: reduce,
      size: size,
    ),
    child: child,
  ),
);

/// Runs the clock [seconds] in 50 ms frames (the screen caps one frame at 0.1 s).
Future<void> _run(WidgetTester t, double seconds) async {
  for (var i = 0; i < (seconds * 20).round(); i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _size(WidgetTester t, [double w = 420, double h = 900]) async {
  t.view.physicalSize = Size(w, h);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

/// Index of the door showing [label].
int _doorWith(WidgetTester t, String label, int n) {
  for (var i = 0; i < n; i++) {
    final f = find.byKey(DoorRunnerIds.door(i));
    if (f.evaluate().isNotEmpty &&
        find
            .descendant(of: f, matching: find.text(label))
            .evaluate()
            .isNotEmpty) {
      return i;
    }
  }
  fail('no door shows $label');
}

Future<void> _start(
  WidgetTester t,
  Widget screen, {
  bool reduce = false,
}) async {
  await t.pumpWidget(_app(screen, reduce: reduce));
  await t.tap(find.byKey(DoorRunnerIds.start));
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
}

DoorRunnerScreen _screen(
  QuizSession s,
  MiniGameLevel l, {
  List<AnswerResult>? log,
  void Function(int)? onScore,
  VoidCallback? onExit,
  int seed = 1,
}) => DoorRunnerScreen(
  session: s,
  level: l,
  onExit: onExit ?? () {},
  onAnswered: log == null ? null : (r, _) => log.add(r),
  onScore: onScore,
  random: Random(seed),
);

/// The lane's x on screen: the centre of the door of that lane is the runner's x when it stands there.
double _runnerX(WidgetTester t) =>
    t.getCenter(find.byKey(DoorRunnerIds.runner)).dx;

double _runnerY(WidgetTester t) =>
    t.getCenter(find.byKey(DoorRunnerIds.runner)).dy;

/// A point in the empty sky above the lane [i] (no door is there).
Offset _skyOfLane(WidgetTester t, int i, int lanes) {
  final f = t.getRect(find.byKey(DoorRunnerIds.field));
  return Offset(f.left + f.width / lanes * (i + 0.5), f.top + 6);
}

void main() {
  testWidgets('B1. a tap on a lane moves the runner to that lane', (t) async {
    await _size(t);
    await _start(t, _screen(_session(), const MiniGameLevel.older()));
    final x0 = _runnerX(t); // middle lane of three
    await t.tapAt(_skyOfLane(t, 0, 3));
    await _run(t, 0.4);
    expect(_runnerX(t), lessThan(x0 - 20));
    await t.tapAt(_skyOfLane(t, 2, 3));
    await _run(t, 0.4);
    expect(_runnerX(t), greaterThan(x0 + 20));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'B2. a tap on a door: the runner rushes up to it, then the door is picked',
    (t) async {
      await _size(t);
      final log = <AnswerResult>[];
      await _start(
        t,
        _screen(_session(), const MiniGameLevel.older(), log: log),
      );
      final y0 = _runnerY(t);
      final right = _doorWith(t, 'Beta', 3);
      await t.tap(find.byKey(DoorRunnerIds.door(right)));
      await _run(t, 0.15);
      expect(log, isEmpty, reason: 'not picked while still running');
      expect(
        _runnerY(t),
        lessThan(y0 - 5),
        reason: 'the runner is on its way up',
      );
      await _run(t, 0.5);
      expect(log, hasLength(1));
      expect(log.first.correct, isTrue);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('B3. a swipe up on a lane zaps the runner to that lane\'s door', (
    t,
  ) async {
    await _size(t);
    final log = <AnswerResult>[];
    await _start(t, _screen(_session(), const MiniGameLevel.older(), log: log));
    final right = _doorWith(t, 'Beta', 3);
    final at = _skyOfLane(t, right, 3) + const Offset(0, 120);
    await t.flingFrom(at, const Offset(0, -150), 1500);
    await t.pump();
    await _run(t, 0.3); // a zap is quicker than a rush
    expect(log, hasLength(1));
    expect(log.first.correct, isTrue);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'B4. the question pop-up holds the runner mid-rush until it is closed',
    (t) async {
      await _size(t);
      final log = <AnswerResult>[];
      await _start(
        t,
        _screen(_session(), const MiniGameLevel.older(), log: log),
      );
      await t.tap(find.byKey(DoorRunnerIds.door(_doorWith(t, 'Beta', 3))));
      await _run(t, 0.1);
      await t.tap(find.byKey(DoorRunnerIds.question));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(DoorRunnerIds.questionDialog), findsOneWidget);
      final y = _runnerY(t);
      final doorY = t.getTopLeft(find.byKey(DoorRunnerIds.door(0))).dy;
      await _run(t, 4);
      expect(_runnerY(t), y, reason: 'the runner waits behind the pop-up');
      expect(t.getTopLeft(find.byKey(DoorRunnerIds.door(0))).dy, doorY);
      expect(log, isEmpty);
      await t.tap(find.byKey(DoorRunnerIds.questionBack));
      await t.pump(const Duration(milliseconds: 400));
      await _run(t, 4); // count-in, then the rush ends in a pick
      expect(log, hasLength(1));
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('B5. reduced motion: a door tap picks at once', (t) async {
    await _size(t);
    final log = <AnswerResult>[];
    await _start(
      t,
      _screen(_session(), const MiniGameLevel.older(), log: log),
      reduce: true,
    );
    await t.tap(find.byKey(DoorRunnerIds.door(_doorWith(t, 'Beta', 3))));
    await t.pump();
    expect(log, hasLength(1));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('K1. phone: no keyboard tips anywhere (390x844)', (t) async {
    await _size(t, 390, 844);
    await t.pumpWidget(
      _app(
        _screen(_session(), const MiniGameLevel.older()),
        size: const Size(390, 844),
      ),
    );
    expect(
      find.textContaining('Enter'),
      findsNothing,
      reason: 'Start has no key tip',
    );
    expect(find.text('Start'), findsWidgets);
    await t.tap(find.byKey(DoorRunnerIds.start));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('door_runner.keys')), findsNothing);
    expect(find.text('Esc'), findsNothing);
    expect(find.text('L'), findsNothing);
    expect(find.text('1'), findsNothing, reason: 'no door number badges');
    await t.tap(find.byKey(DoorRunnerIds.question));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Back to the game'), findsOneWidget);
    expect(find.text('1'), findsNothing, reason: 'no answer numbers');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('K2. laptop: keyboard tips shown (1280x720)', (t) async {
    await _size(t, 1280, 720);
    await t.pumpWidget(
      _app(
        _screen(_session(), const MiniGameLevel.older()),
        size: const Size(1280, 720),
      ),
    );
    expect(find.textContaining('(Enter'), findsWidgets);
    await t.tap(find.byKey(DoorRunnerIds.start));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('door_runner.keys')), findsOneWidget);
    expect(find.text('Esc'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });
}
