import 'package:flutter/widgets.dart';

/// Stable test ids of the lesson screen (the template's `TestIds` and the web shell use these).
abstract final class LessonIds {
  static const screen = Key('lesson.screen');
  static const skip = Key('lesson.skip');
  static const next = Key('lesson.next');
  static const prev = Key('lesson.prev');
  static const tryIt = Key('lesson.try');
  static const diagram = Key('lesson.diagram');
  static const progress = Key('lesson.progress');

  /// The topic page: the lesson and the questions side by side.
  static const topicPage = Key('topic.page');
  static const topicRead = Key('topic.read');
  static const topicStart = Key('topic.start');

  /// The small dot that says the lesson changed since it was read.
  static const updatedDot = Key('lesson.updated');
}
