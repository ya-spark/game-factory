import 'package:game_wingy/wingy.dart';

/// Wingy that plays itself, for the speed test: it flaps toward the next gap and starts a new run
/// when it crashes, so the stick can be measured without anyone holding the remote.
class SelfPlayingGame extends WingyGame {
  SelfPlayingGame({required super.run});

  int runs = 1;
  int bestPairs = 0;

  @override
  void update(double dt) {
    if (run.isDead) {
      runs++;
      newRun(WingyRun(paletteStart: runs % paletteOrder.length));
    }
    if (run.phase == RunPhase.ready) {
      tap();
    } else if (run.canDash) {
      dash();
    } else if (!run.isDashing && run.y > _aim() && run.vy >= 0) {
      tap();
    }
    super.update(dt);
    if (run.pairsPassed > bestPairs) bestPairs = run.pairsPassed;
  }

  /// The height to flap at: a little below the middle of the next gap still ahead of the flyer.
  double _aim() {
    const back = WingyWorld.heroX - WingyWorld.heroRadius;
    for (final p in run.pairs) {
      if (p.right > back) return p.centerY + p.gapHeight * 0.2;
    }
    return WingyWorld.heroStartY;
  }
}
