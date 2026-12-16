import 'dart:async';

import 'package:flutter/material.dart';

import '../../host/game_host.dart';

/// Stable test ids of the score chip (hard rule 4).
abstract final class ScoreChipIds {
  static const chip = Key('frame.scoreChip');
}

/// The numbers a container shows about the game being played (W7): the score of the round, the best score, the
/// game's own stars and a short progress text (a level). A game reports what it has through
/// [BuildContext.reportGameScore]; a number it never reports stays null and is not shown. The container (the web
/// shell) owns one board per game on screen and draws it in a [GameScoreChip] and in its side panel.
class GameScoreBoard extends ChangeNotifier {
  int? _score;
  int? _best;
  int? _stars;
  int _starsMax = 3;
  String? _progress;
  bool _disposed = false;

  /// Score of the round on screen, or null when the game reports none.
  int? get score => _score;

  /// Best score of this game on this device, or null.
  int? get best => _best;

  /// Stars earned (0 to [starsMax]), or null when the game has none.
  int? get stars => _stars;
  int get starsMax => _starsMax;

  /// A short progress text of the game (for example "Level 3"), or null.
  String? get progress => _progress;

  /// True when there is nothing to show.
  bool get isEmpty => _score == null && _best == null && _stars == null;

  /// Sets the numbers that are given; an argument left out keeps the value it had.
  void report({int? score, int? best, int? stars, int? starsMax, String? progress}) {
    var changed = false;
    if (score != null && score != _score) {
      _score = score;
      changed = true;
    }
    if (best != null && best != _best) {
      _best = best;
      changed = true;
    }
    if (stars != null && stars != _stars) {
      _stars = stars;
      changed = true;
    }
    if (starsMax != null && starsMax != _starsMax) {
      _starsMax = starsMax;
      changed = true;
    }
    if (progress != null && progress != _progress) {
      _progress = progress;
      changed = true;
    }
    if (changed) _notify();
  }

  /// A new round: the round's score and stars start again; the best stays.
  void newRound() {
    if (_score == null && _stars == null) return;
    _score = null;
    _stars = null;
    _notify();
  }

  /// Another game: nothing carries over.
  void clear() {
    if (isEmpty && _progress == null) return;
    _score = _best = _stars = null;
    _progress = null;
    _notify();
  }

  // The report may come from inside a setState: tell the listeners after the current frame work.
  void _notify() => scheduleMicrotask(() {
        if (!_disposed) notifyListeners();
      });

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// A game reports its numbers to the container's board (nothing happens when the container has none).
extension GameScoreReport on BuildContext {
  void reportGameScore({int? score, int? best, int? stars, int? starsMax, String? progress}) {
    GameHostScope.of(this)
        .scoreBoard(this)
        ?.report(score: score, best: best, stars: stars, starsMax: starsMax, progress: progress);
  }
}

/// "Score 120 · Best 340 · ★★☆": only the parts the board has. Null when the board is empty.
String? gameScoreText(GameScoreBoard b) {
  final parts = <String>[
    if (b.score != null) 'Score ${b.score}',
    if (b.best != null) 'Best ${b.best}',
    if (b.stars != null)
      '${'★' * b.stars!.clamp(0, b.starsMax)}${'☆' * (b.starsMax - b.stars!.clamp(0, b.starsMax))}',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// The shared score chip: a small pill, one line, top centre of the play area. It sits above the game (never over
/// the game's own controls) and draws nothing while the board is empty.
class GameScoreChip extends StatelessWidget {
  const GameScoreChip({super.key, required this.board});
  final GameScoreBoard board;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: board,
        builder: (context, _) {
          final text = gameScoreText(board);
          if (text == null) return const SizedBox.shrink();
          final theme = Theme.of(context);
          return Semantics(
            container: true,
            label: text.replaceAll('★', 'star ').replaceAll('☆', 'empty star '),
            excludeSemantics: true,
            child: Center(
              child: Container(
                key: ScoreChipIds.chip,
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: ShapeDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  text,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          );
        },
      );
}
