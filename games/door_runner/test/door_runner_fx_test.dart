// The Phase B animations (owner, 19 Dec 2026): door slam, dazed runner, streak flame and shake, reduced motion, pause.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_door_runner/src/rules/door_runner_rules.dart';
import 'package:game_door_runner/src/ui/door_runner_fx.dart';

void main() {
  test('streakTier: 0 below 3, then 3, 5, 8, 12', () {
    expect(
      [
        for (final s in [0, 2, 3, 4, 5, 7, 8, 11, 12, 40]) streakTier(s),
      ],
      [0, 0, 1, 1, 2, 2, 3, 3, 4, 4],
    );
  });

  test('a right door: opens over openTime with sparkles and a coin, both gone after their life', () {
    final fx = DoorRunnerFx();
    expect(
      fx.doorOpen(1, animate: true),
      1,
      reason: 'nothing slammed: the door just shows open',
    );
    fx.doorOpens(1, Colors.amber);
    expect(fx.bursts, hasLength(1));
    expect(fx.coins, hasLength(1));
    expect(fx.doorOpen(1, animate: true), 0);
    fx.age(DoorRunnerFx.openTime / 2);
    expect(fx.doorOpen(1, animate: true), closeTo(0.5, 0.01));
    expect(
      fx.doorOpen(0, animate: true),
      1,
      reason: 'other doors are not affected',
    );
    expect(
      fx.doorOpen(1, animate: false),
      1,
      reason: 'reduced motion: open at once',
    );
    for (var i = 0; i < 30; i++) {
      fx.age(0.05);
    }
    expect(fx.doorOpen(1, animate: true), 1);
    expect(fx.bursts, isEmpty);
    expect(fx.coins, isEmpty);
  });

  test('a wrong door: the runner bounces back and the door wobbles, then both settle', () {
    final fx = DoorRunnerFx();
    expect(fx.runnerBounce(), 0);
    expect(fx.doorWobble(2), 0);
    fx.dazed(2);
    fx.age(0.1);
    expect(fx.runnerBounce(), greaterThan(0.2));
    expect(fx.doorWobble(2), isNot(0));
    expect(fx.doorWobble(0), 0, reason: 'only the wrong door wobbles');
    fx.age(1);
    expect(fx.runnerBounce(), 0);
    expect(fx.doorWobble(2), 0);
    fx.dazed(1);
    fx.newQuestion();
    expect(fx.runnerBounce(), 0, reason: 'a new question clears the daze');
  });

  test('the streak going up: a flame and a short shake that runs out; no shake from a plain float text', () {
    final fx = DoorRunnerFx();
    fx.floatText('+10', 0, Colors.white);
    expect(fx.shake, 0);
    fx.streakUp(0);
    expect(fx.flames, hasLength(1));
    expect(fx.shake, DoorRunnerFx.shakeTime);
    fx.age(DoorRunnerFx.shakeTime + 0.01);
    expect(fx.shake, 0);
    for (var i = 0; i < 40; i++) {
      fx.age(0.05);
    }
    expect(fx.flames, isEmpty);
    expect(fx.texts, isEmpty);
  });

  test('a frozen clock (pause) ages nothing: the caller simply does not call age, and age(0) changes nothing', () {
    final fx = DoorRunnerFx()
      ..doorOpens(0, Colors.amber)
      ..dazed(1)
      ..streakUp(0);
    final shake = fx.shake;
    fx.age(0);
    expect(fx.openAge, 0);
    expect(fx.dazeAge, 0);
    expect(fx.shake, shake);
    expect(fx.flames.single.age, 0);
  });
}
