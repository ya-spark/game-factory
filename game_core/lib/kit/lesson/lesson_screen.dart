import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/content/lesson.dart';
import '../remote/remote_control.dart';
import 'lesson_diagram.dart';
import 'lesson_ids.dart';

/// A topic's lesson: one section at a time as a card (explain, worked example, tip, hand-off).
/// It does no saving and no navigation of its own: the caller gets [onSection], [onSkip] and
/// [onTry]. No title bar (the host shows the name); a lesson card scrolls inside itself.
///
/// Layouts: phone portrait is one column (diagram above the text); a wide or landscape window
/// puts the diagram left and the text right. Skip is always visible in the top row.
class LessonScreen extends StatefulWidget {
  const LessonScreen({
    super.key,
    required this.lesson,
    required this.onSkip,
    required this.onTry,
    this.onSection,
    this.onBack,
    this.initialSection = 0,
    this.skipLabel = 'Skip to questions',
  });

  final Lesson lesson;
  final int initialSection;

  /// "Skip to questions" in the top row.
  final VoidCallback onSkip;

  /// The last card's button: start [count] questions.
  final void Function(int count) onTry;

  /// The card now shown (to remember where the child was).
  final void Function(int index)? onSection;

  /// Back arrow in the top row; null hides it.
  final VoidCallback? onBack;
  final String skipLabel;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  late int _i = widget.initialSection.clamp(
    0,
    widget.lesson.sections.length - 1,
  );

  /// Steps revealed per example section index (starts at 1).
  final Map<int, int> _shown = {};

  List<LessonSection> get _sections => widget.lesson.sections;
  LessonSection get _sec => _sections[_i];
  bool get _last => _i == _sections.length - 1;

  int _stepsShown(int i) {
    final s = _sections[i];
    return s.type == LessonSectionType.example
        ? (_shown[i] ?? 1).clamp(1, s.steps.length)
        : 0;
  }

  bool get _stepsPending =>
      _sec.type == LessonSectionType.example &&
      _stepsShown(_i) < _sec.steps.length;

  void _go(int to) {
    if (to < 0 || to >= _sections.length) return;
    setState(() => _i = to);
    widget.onSection?.call(to);
  }

  void _main() {
    if (_stepsPending) {
      setState(() => _shown[_i] = _stepsShown(_i) + 1);
    } else if (_last) {
      widget.onTry(_sec.count);
    } else {
      _go(_i + 1);
    }
  }

  void _back() {
    if (_sec.type == LessonSectionType.example && _stepsShown(_i) > 1) {
      setState(() => _shown[_i] = _stepsShown(_i) - 1);
    } else {
      _go(_i - 1);
    }
  }

  /// The diagram of the card: the latest revealed step that has one, else the section's own.
  LessonDiagram? get _diagram {
    final s = _sec;
    if (s.type == LessonSectionType.example) {
      for (var k = _stepsShown(_i) - 1; k >= 0; k--) {
        if (s.steps[k].diagram != null) return s.steps[k].diagram;
      }
    }
    return s.diagram;
  }

  String get _mainLabel => _stepsPending
      ? 'Show next step'
      : _last
      ? 'Try ${_sec.count} questions'
      : 'Next';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final page = Scaffold(
      key: LessonIds.screen,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >= 700 ||
                (box.maxWidth > box.maxHeight * 1.15 && box.maxWidth >= 560);
            final textScale = MediaQuery.textScalerOf(context).scale(1);
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: box.maxWidth < 420 ? 16 : 20,
                  ),
                  child: Column(
                    children: [
                      _topRow(theme),
                      Expanded(
                        child: wide
                            ? _wideCard(theme, box, textScale)
                            : _phoneCard(theme, box),
                      ),
                      if (!wide) _buttons(theme),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    // On a TV the arrows move between the buttons (and scroll the text); OK goes on.
    if (RemoteControl.on) {
      return RemoteButtons(step: (_i, _stepsShown(_i)), child: page);
    }
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): _main,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): _back,
      },
      child: Focus(autofocus: true, child: page),
    );
  }

  Widget _topRow(ThemeData theme) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          if (widget.onBack != null && !RemoteControl.on)
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: widget.onBack,
            ),
          Expanded(
            child: Semantics(
              label: 'Section ${_i + 1} of ${_sections.length}',
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  key: LessonIds.progress,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var k = 0; k < _sections.length; k++)
                      Container(
                        width: k == _i ? 18 : 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: k == _i
                              ? theme.colorScheme.primary
                              : k < _i
                              ? theme.colorScheme.primary.withValues(alpha: .45)
                              : theme.colorScheme.outlineVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: TextButton(
              key: LessonIds.skip,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: widget.onSkip,
              child: Text(
                widget.skipLabel,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _phoneCard(ThemeData theme, BoxConstraints box) {
    final d = _diagram;
    final dh = (box.maxHeight * .27).clamp(150.0, 220.0);
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (d != null) _diagramBox(theme, d, dh),
            if (d != null) const SizedBox(height: 12),
            ..._content(theme, 17),
          ],
        ),
      ),
    );
  }

  Widget _wideCard(ThemeData theme, BoxConstraints box, double textScale) {
    final d = _diagram;
    final big = box.maxWidth >= 1000;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (d != null) ...[
          Expanded(
            flex: 9,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _diagramBox(theme, d, null),
            ),
          ),
          const SizedBox(width: 20),
        ],
        Expanded(
          flex: d != null ? 11 : 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _content(theme, big ? 18 : 16),
                  ),
                ),
              ),
              _buttons(theme),
            ],
          ),
        ),
      ],
    );
  }

  Widget _diagramBox(ThemeData theme, LessonDiagram d, double? height) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    Widget view = Container(
      key: ValueKey(d),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: LessonDiagramView(d),
      ),
    );
    view = AnimatedSwitcher(
      duration: animate ? const Duration(milliseconds: 220) : Duration.zero,
      child: view,
    );
    return SizedBox(key: LessonIds.diagram, height: height, child: view);
  }

  List<Widget> _content(ThemeData theme, double size) {
    final base = theme.textTheme.bodyLarge!.copyWith(
      fontSize: size,
      height: 1.45,
    );
    final s = _sec;
    switch (s.type) {
      case LessonSectionType.explain:
        return [
          _heading(theme, s.heading),
          for (final p in s.text)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LessonRichText(p, style: base),
            ),
          for (final k in s.keyTerms)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: k.term,
                      style: base.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    TextSpan(text: ': ${k.meaning}', style: base),
                  ],
                ),
              ),
            ),
        ];
      case LessonSectionType.example:
        final n = _stepsShown(_i);
        return [
          _heading(theme, s.heading),
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: LessonRichText(
              s.problem,
              style: base.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
          ),
          for (var k = 0; k < n; k++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 13,
                    backgroundColor: theme.colorScheme.primary,
                    child: Text(
                      '${k + 1}',
                      style: TextStyle(
                        color: theme.colorScheme.onPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: LessonRichText(s.steps[k].text, style: base)),
                ],
              ),
            ),
          if (n >= s.steps.length)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, size: 22),
                  const SizedBox(width: 8),
                  Flexible(
                    child: LessonRichText(
                      'Answer: ${s.answer}',
                      style: base.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
        ];
      case LessonSectionType.tip:
        return [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lightbulb_outline,
                  color: theme.colorScheme.onTertiaryContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LessonRichText(
                    s.text.isEmpty ? '' : s.text.first,
                    style: base.copyWith(
                      color: theme.colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ];
      case LessonSectionType.tryIt:
        return [
          _heading(theme, s.text.isEmpty ? 'Ready to try it?' : s.text.first),
          Text(
            widget.lesson.title,
            style: base.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'You will answer ${s.count} questions on this topic.',
            style: base,
          ),
        ];
    }
  }

  Widget _heading(ThemeData theme, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: theme.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          fontSize: 22,
        ),
      ),
    ),
  );

  Widget _buttons(ThemeData theme) {
    final tryNow = _last && !_stepsPending;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          OutlinedButton(
            key: LessonIds.prev,
            style: OutlinedButton.styleFrom(minimumSize: const Size(96, 48)),
            onPressed: _i == 0 && _stepsShown(_i) <= 1 ? null : _back,
            child: const Text('Back'),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              key: tryNow ? LessonIds.tryIt : LessonIds.next,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _main,
              child: Text(_mainLabel, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }
}

/// Plain lesson text with `*bold*` words and `{n/d}` stacked fractions (the only two markers).
class LessonRichText extends StatelessWidget {
  const LessonRichText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  static final RegExp _marker = RegExp(r'\*([^*]+)\*|\{(\d+)/(\d+)\}');

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    var at = 0;
    for (final m in _marker.allMatches(text)) {
      if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
      if (m.group(1) != null) {
        spans.add(
          TextSpan(
            text: m.group(1),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        );
      } else {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: _Fraction(m.group(2)!, m.group(3)!, style),
          ),
        );
      }
      at = m.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    // The visible plain text for screen readers: "3/4".
    final plain = text.replaceAllMapped(
      _marker,
      (m) => m.group(1) ?? '${m.group(2)}/${m.group(3)}',
    );
    return Semantics(
      label: plain,
      excludeSemantics: true,
      child: Text.rich(TextSpan(style: style, children: spans)),
    );
  }
}

class _Fraction extends StatelessWidget {
  const _Fraction(this.top, this.bottom, this.style);
  final String top;
  final String bottom;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final small = style.copyWith(
      fontSize: (style.fontSize ?? 16) * .78,
      height: 1.05,
      fontWeight: FontWeight.w700,
    );
    final color = style.color ?? Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(top, style: small),
            Container(
              height: 1.5,
              color: color,
              margin: const EdgeInsets.symmetric(vertical: 1),
            ),
            Text(bottom, style: small),
          ],
        ),
      ),
    );
  }
}
