import 'package:flutter/widgets.dart';

/// Stable test ids of the shared results screen (hard rule 4).
abstract final class RoundResultIds {
  static const panel = Key('results.panel');
  static const stars = Key('results.stars');
  static const score = Key('results.score');
  static const streak = Key('results.streak');
  static const next = Key('results.next');
  static const again = Key('results.again');
  static const done = Key('results.done');

  /// Arcade results: the ten dots and "N of last 10", the best-so-far chip, and the one short line that pulls the player back.
  static const lastTen = Key('results.last_ten');
  static const best = Key('results.best');
  static const line = Key('results.line');
}

/// Stable test ids of the shared next-topic screen (hard rule 4).
abstract final class NextTopicIds {
  static const card = Key('nextTopic.card');
  static const headline = Key('nextTopic.headline');
  static const allDone = Key('nextTopic.allDone');
  static const next = Key('nextTopic.next');
  static const countdown = Key('nextTopic.countdown');
  static const ring = Key('nextTopic.ring');
  static const go = Key('nextTopic.go');
  static const stop = Key('nextTopic.stop');
  static const close = Key('nextTopic.close');
  static const burst = Key('nextTopic.burst');
}
