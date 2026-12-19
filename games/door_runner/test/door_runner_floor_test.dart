// The floor lines move exactly as fast as the doors (owner, 19 Dec 2026): one `travel` number from the same tick as the
// door approach, so no separate clock, speed or easing.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/engine/engine.dart';
import 'package:game_door_runner/door_runner.dart';
import 'package:game_door_runner/src/rules/door_runner_race.dart';
import 'package:game_door_runner/src/rules/door_runner_rules.dart';
import 'package:game_door_runner/src/rules/door_runner_state.dart';
import 'package:game_door_runner/src/ui/door_runner_field.dart';
import 'package:game_door_runner/src/ui/door_runner_view.dart';

List<Door> _doors(int n, {int right = 1}) => [
  for (var i = 0; i < n; i++) Door('D$i', i == right),
];

DoorRunnerState _older() => DoorRunnerState(
  settings: DoorRunSettings.forLevel(const MiniGameLevel.older()),
  level: const MiniGameLevel.older(),
)..startQuestion(_doors(3));

/// How far the door and a floor line moved in depth between two states.
double _lineMove(int k, double travelA, double travelB) {
  final a = DoorRunnerGeometry.floorLineDepth(k, travelA);
  final b = DoorRunnerGeometry.floorLineDepth(k, travelB);
  return b >= a
      ? b - a
      : b + DoorRunnerGeometry.floorSpan - a; // the line wrapped round
}

void main() {
  test('every tick: the floor lines move by exactly the depth the doors move, at any speed', () {
    final s = _older();
    var approach = s.approach;
    var travel = s.travel;
    final dts = [0.016, 0.033, 0.1, 0.05, 0.016];
    for (var i = 0; i < 60; i++) {
      // Speed changes: the slow zone, the streak ramp.
      s.setSlow(i % 7 < 3);
      s.run.streak = i % 5; // ramps the doors
      s.tick(dts[i % dts.length]);
      final doorMove =
          DoorRunnerGeometry.depth(s.approach) -
          DoorRunnerGeometry.depth(approach);
      for (var k = 0; k < DoorRunnerGeometry.floorLines; k++) {
        expect(
          _lineMove(k, travel, s.travel),
          closeTo(doorMove, 1e-9),
          reason: 'line $k tick $i',
        );
      }
      approach = s.approach;
      travel = s.travel;
    }
    expect(
      s.travel,
      closeTo(s.approach, 1e-9),
      reason: 'first question: travel is the approach',
    );
  });

  test('the floor stands still when the doors do: paused, rushing, answered, and never runs back', () {
    final s = _older();
    s.tick(1);
    final t0 = s.travel;
    s.pause();
    s.tick(5);
    expect(s.travel, t0, reason: 'paused');
    s.resume();
    s.rushTo(0);
    s.tick(0.1);
    expect(s.travel, t0, reason: 'the doors hold still during a rush');
    s.tick(1);
    final answered = s.travel;
    expect(s.phase, DoorPhase.answered);
    s.tick(3);
    expect(s.travel, answered, reason: 'answered');
    s.startQuestion(_doors(3));
    expect(
      s.travel,
      answered,
      reason: 'a new question does not reset the floor',
    );
    s.tick(1);
    expect(s.travel, greaterThan(answered));
    // The doors came all the way (approach 1) and the floor travelled the same distance.
    final d = _older();
    d.tick(30);
    expect(d.approach, 1.0);
    expect(d.travel, closeTo(1.0, 1e-9));
  });

  test('the doors that reach the runner end the question as timed out; a pick does not', () {
    final s = _older()..lane = 0;
    final p = s.tick(30)!;
    expect(p.outcome, DoorOutcome.wrong);
    expect(p.timedOut, isTrue);
    final z = _older();
    final pick = z.zap(0)!;
    expect(pick.outcome, DoorOutcome.wrong);
    expect(pick.timedOut, isFalse);
  });

  test('race: the floor travel follows the doors too', () {
    final r = DoorRaceState(
      settings: DoorRunSettings.forLevel(const MiniGameLevel.older()),
      level: const MiniGameLevel.older(),
    )..startQuestion(_doors(3));
    r.tick(2);
    r.pause();
    r.tick(5);
    expect(r.travel, closeTo(r.approach, 1e-9));
    expect(r.travel, greaterThan(0));
    final t0 = r.travel;
    r.tick(1);
    expect(r.travel, t0, reason: 'paused');
  });

  testWidgets(
    'the scene draws its floor from the view travel, which follows the doors (and not at all when paused)',
    (t) async {
      t.view.physicalSize = const Size(420, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      DoorRunnerView view(
        double approach,
        double travel, {
        bool paused = false,
      }) => DoorRunnerView(
        question: 'Q?',
        doors: const [DoorView('a'), DoorView('b'), DoorView('c')],
        lane: 1,
        approach: approach,
        travel: travel,
        paused: paused,
      );
      Widget app(DoorRunnerView v) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 700,
            child: DoorRunnerField(view: v, onZap: (_) {}),
          ),
        ),
      );
      ScenePainter painter() => t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter)
          .whereType<ScenePainter>()
          .single;
      await t.pumpWidget(app(view(0.3, 0.3)));
      expect(painter().travel, 0.3);
      await t.pump(const Duration(seconds: 2));
      expect(
        painter().travel,
        0.3,
        reason: 'the field has no clock of its own for the floor',
      );
      await t.pumpWidget(app(view(0.5, 0.5, paused: true)));
      await t.pump(const Duration(seconds: 2));
      expect(painter().travel, 0.5);
    },
  );
}
