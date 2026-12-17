import 'package:flutter/material.dart';

import '../../engine/content/lesson.dart';
import 'lesson_ids.dart';

/// The topic page of a topic that has a lesson: its name, what the lesson covers, and two big choices
/// ("Read the lesson", "Start the questions"). No title bar (the host shows the name); it scrolls, so
/// large text never breaks it. A small dot and words say when the lesson changed since the child read it.
class TopicLessonPage extends StatelessWidget {
  const TopicLessonPage({
    super.key,
    required this.title,
    required this.lesson,
    required this.onRead,
    required this.onStart,
    this.updated = false,
    this.seen = false,
    this.onBack,
  });

  final String title;
  final Lesson lesson;
  final VoidCallback onRead;
  final VoidCallback onStart;

  /// The lesson changed since the child read it.
  final bool updated;

  /// The child read the lesson (or skipped it) before: "Start the questions" is the main button.
  final bool seen;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final read = FilledButton.icon(
      key: LessonIds.topicRead,
      onPressed: onRead,
      icon: const Icon(Icons.auto_stories_outlined),
      label: Text('Read the lesson (about ${lesson.readMinutes} min)'),
    );
    final start = FilledButton.icon(
      key: LessonIds.topicStart,
      onPressed: onStart,
      icon: const Icon(Icons.quiz_outlined),
      label: const Text('Start the questions'),
    );
    Widget quiet(Widget b) => Theme(
      data: theme.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.secondaryContainer,
            foregroundColor: scheme.onSecondaryContainer,
          ),
        ),
      ),
      child: b,
    );
    return Scaffold(
      key: LessonIds.topicPage,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onBack != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'Back',
                        icon: const Icon(Icons.arrow_back),
                        onPressed: onBack,
                      ),
                    ),
                  Semantics(
                    header: true,
                    child: Text(title, style: theme.textTheme.headlineSmall),
                  ),
                  const SizedBox(height: 8),
                  Text(lesson.summary, style: theme.textTheme.bodyLarge),
                  if (updated) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      container: true,
                      label: 'Lesson updated since you read it',
                      child: Row(
                        children: [
                          Container(
                            key: LessonIds.updatedDot,
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: scheme.error,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Lesson updated',
                            style: theme.textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  // The button to do next is the strong one: reading first, or the questions after a lesson.
                  if (seen && !updated) ...[
                    start,
                    const SizedBox(height: 12),
                    quiet(read),
                  ] else ...[
                    read,
                    const SizedBox(height: 12),
                    quiet(start),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
