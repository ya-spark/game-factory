import 'package:flutter/widgets.dart';

/// Stable test ids of the shared results screen (hard rule 4).
abstract final class RoundResultIds {
  static const panel = Key('results.panel');
  static const stars = Key('results.stars');
  static const score = Key('results.score');
  static const streak = Key('results.streak');
  static const next = Key('results.next');
  static const nextUp = Key('results.nextUp');
  static const again = Key('results.again');
  static const done = Key('results.done');
}
