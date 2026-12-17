import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/profile/child_profile.dart';
import '../../core/content/learning_service.dart';
import '../../core/services.dart';

import 'package:game_core/engine/engine.dart';
import 'package:game_core/kit/kit.dart' show LessonScreen, TopicLessonPage;

import '../exam_practice.dart';
import '../rules_dialog.dart';
import '../kit/ds_bars.dart';
import '../kit/ds_cards.dart';
import '../kit/ds_buttons.dart';
import '../kit/ds_chips.dart';

import 'package:game_flash_review/flash_review.dart';

import '../mistakes_round.dart';
import '../quick_quiz_screen.dart';
import '../test_ids.dart';
import '../theme/app_theme.dart';
import '../theme/design_scope.dart';
import '../trail_screen.dart';
import 'tab_data.dart';
import 'topic_map_view.dart';

/// Study mode pages: Learn, Map, Progress and Revise (the bottom bar picks one with [page]).
/// Practice is untimed, uses the Quick quiz in study mode and shows the explanation after
/// every answer. Accuracy shows only in apps that allow it (not Scout).
class StudyTab extends StatefulWidget {
  const StudyTab({
    super.key,
    required this.child,
    required this.page,
    this.loaders,
    this.registry,
  });
  final ChildProfile child;

  /// The games the trail may start (Study mode).
  final MiniGameRegistry? registry;

  /// `learn`, `map`, `progress` or `revise`.
  final String page;
  final TabLoaders? loaders;

  @override
  State<StudyTab> createState() => _StudyTabState();
}

class _StudyData {
  const _StudyData(
    this.open,
    this.packs, [
    this.topics,
    this.lessons = const {},
  ]);
  final List<PoolItem> open;
  final List<LoadedPack> packs;

  /// The lesson of each topic that has one, by topic key (for the Lesson button and its dot).
  final Map<String, Lesson> lessons;

  /// `topics.yaml` (the teaching order) when the app bundles it; the Map falls back to id order.
  final Topics? topics;
}

typedef _Topic = ({
  String subject,
  int year,
  String topic,
  List<PoolItem> items,
});

class _StudyTabState extends State<StudyTab> {
  Future<_StudyData>? _data;

  TabLoaders get _loaders => widget.loaders ?? TabLoaders.of(context);

  String? _mapSubject;
  int? _mapYear;

  Future<_StudyData> _load() async {
    final learning = ServicesScope.of(context).learning;
    final open = await _loaders.openItems(widget.child.id);
    final packs = await _loaders.packs();
    final topics = widget.page == 'map' ? await _loadTopics() : null;
    return _StudyData(
      open,
      packs,
      topics,
      widget.page == 'learn' ? await _loadLessons(learning, open) : const {},
    );
  }

  /// Reads the lesson of every topic that has one (a few small files; a topic with none is skipped).
  Future<Map<String, Lesson>> _loadLessons(
    LearningService? learning,
    List<PoolItem> open,
  ) async {
    if (learning == null) return const {};
    final out = <String, Lesson>{};
    final seen = <String>{};
    for (final p in open) {
      final k = topicKey(p.subject, p.year, p.topic);
      if (!seen.add(k)) continue;
      final l = await learning.lessonForTopic(p.subject, p.year, p.topic);
      if (l != null) out[k] = l;
    }
    return out;
  }

  Future<Topics?> _loadTopics() async {
    try {
      final bundle = DefaultAssetBundle.of(context);
      return Topics.parse(
        await bundle.loadString('assets/content/topics.yaml'),
      );
    } on Object {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= _load();
  }

  void _reload() => setState(() => _data = _load());

  /// Starts an untimed practice round on [pool] (default: all open items).
  Future<void> _practice(
    _StudyData d, {
    required String subject,
    required int year,
    String? topic,
    List<PoolItem>? pool,
    bool others = false,
    bool topicPage = true,
  }) async {
    final s = ServicesScope.of(context);
    final nav = Navigator.of(context);
    // A topic with a lesson opens it first (once), with a visible Skip; no lesson: the quiz at once.
    Lesson? lesson;
    if (!others && topic != null) {
      lesson = await s.learning?.lessonForTopic(subject, year, topic);
      if (lesson != null && !mounted) return;
      final state = _lessonState(s, topicKey(subject, year, topic));
      if (lesson != null && state.opensFirst) {
        final go = await _readLesson(
          lesson,
          topicKey(subject, year, topic),
          first: true,
        );
        if (go != true || !mounted) return;
      } else if (lesson != null && topicPage) {
        // Later visits: the topic page offers the lesson again or the questions.
        final go = await _topicPageFor(
          lesson,
          topicKey(subject, year, topic),
          _name(d, subject, year, topic),
        );
        if (go != true || !mounted) return;
      }
    }
    final child = s.profile.children.firstWhere((c) => c.id == widget.child.id);
    final session = QuizSession.start(
      open: pool ?? d.open,
      progress: child.progress,
      packs: d.packs,
      rewardsConfig: s.rewardsFor(s.profile.activeChild),
      subject: subject,
      year: year,
      today: s.profile.today,
      random: Random(),
      types: others
          ? (ItemType.values.toSet()..remove(ItemType.mcq))
          : quickQuizGame.itemTypes,
      topic: topic,
      minPool: 1,
      streakDays: s.profile.displayStreak,
      gameId: others ? flashReviewGame.id : quickQuizGame.id,
    );
    if (session == null) return;
    final game = others ? flashReviewGame : quickQuizGame;
    await nav.push(
      MaterialPageRoute<void>(
        builder: (_) => RulesGate(
          gameId: game.id,
          childId: child.id,
          child: game.build(
            MiniGameContext(
              session: session,
              mode: MiniGameMode.study,
              onAnswered: (r, sess) async =>
                  s.profile.setChildProgress(child.id, sess.progress),
              onExit: () {
                if (nav.mounted) nav.pop();
              },
              onOpenLesson: lesson == null
                  ? null
                  : () => _readLesson(lesson!, topicKey(subject, year, topic!)),
            ),
          ) as Widget,
        ),
      ),
    );
    if (mounted) _reload();
  }

  LessonState _lessonState(Services s, String key) {
    final c = s.profile.children.firstWhere((c) => c.id == widget.child.id);
    return c.progress.lessons[key] ?? const LessonState();
  }

  Future<void> _saveLesson(
    Services s,
    String key,
    LessonState Function(LessonState) f,
  ) {
    final c = s.profile.children.firstWhere((c) => c.id == widget.child.id);
    final now = f(c.progress.lessons[key] ?? const LessonState());
    return s.profile.setChildProgress(
      c.id,
      c.progress.copyWith(lessons: {...c.progress.lessons, key: now}),
    );
  }

  /// Shows the lesson. First visit: Skip and finishing are remembered. [fromTopic] (opened from the topic page or
  /// a card): finishing is remembered too (it clears the "Lesson updated" dot) and the back arrow returns to where
  /// it came from. Opened again from the quiz: nothing is changed and the back button returns to the quiz where it
  /// was. True: go on to the questions.
  Future<bool?> _readLesson(
    Lesson lesson,
    String key, {
    bool first = false,
    bool fromTopic = false,
  }) {
    final s = ServicesScope.of(context);
    final nav = Navigator.of(context);
    return nav.push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => LessonScreen(
          lesson: lesson,
          skipLabel: first || fromTopic
              ? 'Skip to questions'
              : 'Back to questions',
          onBack: () =>
              Navigator.of(ctx).pop(first || fromTopic ? false : true),
          onSkip: () async {
            if (first) {
              await _saveLesson(s, key, (st) => st.copyWith(skipped: true));
            }
            if (ctx.mounted) Navigator.of(ctx).pop(true);
          },
          onTry: (n) async {
            if (first || fromTopic) {
              await _saveLesson(
                s,
                key,
                (st) => st.copyWith(seen: lesson.version),
              );
            }
            if (ctx.mounted) Navigator.of(ctx).pop(true);
          },
        ),
      ),
    );
  }

  /// The topic page of a topic with a lesson: "Read the lesson" and "Start the questions". True: start the questions.
  Future<bool?> _topicPageFor(Lesson lesson, String key, String title) {
    final s = ServicesScope.of(context);
    final nav = Navigator.of(context);
    final st = _lessonState(s, key);
    return nav.push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => TopicLessonPage(
          title: title,
          lesson: lesson,
          seen: !st.opensFirst,
          updated: st.updatedFor(lesson.version),
          onBack: () => Navigator.of(ctx).pop(false),
          onStart: () => Navigator.of(ctx).pop(true),
          onRead: () async {
            final go = await _readLesson(lesson, key, fromTopic: true);
            if (go == true && ctx.mounted) Navigator.of(ctx).pop(true);
          },
        ),
      ),
    );
  }

  /// The Lesson button on a topic card: read it, and "Try questions" at the end starts them.
  Future<void> _lessonFromCard(_StudyData d, _Topic tp, Lesson lesson) async {
    final go = await _readLesson(
      lesson,
      topicKey(tp.subject, tp.year, tp.topic),
      fromTopic: true,
    );
    if (go == true && mounted) {
      await _practice(
        d,
        subject: tp.subject,
        year: tp.year,
        topic: tp.topic,
        topicPage: false,
      );
    } else if (mounted) {
      _reload();
    }
  }

  /// Items in "Today's review" (the same set the round draws from), capped for the screen.
  int _mistakeCount(_StudyData d) {
    final s = ServicesScope.of(context);
    return reviewCount(
      _progressData,
      d.open,
      flash:
          DesignScope.bundleOf(context)?.app.practisesWithFlashCards ?? false,
      today: s.profile.today,
      spaced: s.profile.spacedReview,
    );
  }

  Widget _mistakesEntry(_StudyData d) {
    final t = ThemeTokens.of(context);
    final count = _mistakeCount(d);
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: t.sp('md')),
      child: MistakesEntry(
        count: count,
        onStart: () async {
          await startMistakesRound(
            context,
            childId: widget.child.id,
            open: d.open,
            packs: d.packs,
            mode: MiniGameMode.study,
          );
          if (mounted) _reload();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = ThemeTokens.of(context);
    final title = switch (widget.page) {
      'progress' => 'Progress',
      'revise' => 'Revise',
      'map' => 'Map',
      _ => 'Learn',
    };
    return FutureBuilder<_StudyData>(
      future: _data,
      builder: (context, snap) {
        final d = snap.data;
        return ListView(
          key: switch (widget.page) {
            'progress' => TestIds.progressTab,
            'revise' => TestIds.reviseTab,
            'map' => TestIds.mapTab,
            _ => TestIds.learnTab,
          },
          padding: EdgeInsets.all(t.sp('lg')),
          children: [
            Semantics(
              header: true,
              child: Text(title, style: t.styles['title']!),
            ),
            SizedBox(height: t.sp('md')),
            if (d != null)
              ...switch (widget.page) {
                'progress' => _progress(context, d),
                'revise' => _revise(context, d),
                'map' => _map(context, d),
                _ => _learn(context, d),
              },
          ],
        );
      },
    );
  }

  // ---- shared helpers -------------------------------------------------------------------

  String _name(_StudyData d, String subject, int year, String topic) =>
      topicDisplayName(d.packs, subject, year, topic);

  String _keyName(_StudyData d, String key) {
    final k = splitTopicKey(key);
    return _name(d, k.subject, k.year, k.topic);
  }

  ChildProfile get _child => ServicesScope.of(context).profile.children
      .firstWhere((c) => c.id == widget.child.id, orElse: () => widget.child);

  ChildProgress get _progressData {
    final s = ServicesScope.of(context);
    return s.profile.children
        .firstWhere((c) => c.id == widget.child.id, orElse: () => widget.child)
        .progress;
  }

  bool get _showAccuracy =>
      DesignScope.bundleOf(context)?.app.showsAccuracy ?? true;

  /// Topics of the open items, by year then subject then topic.
  List<_Topic> _topics(_StudyData d) {
    final by = <String, List<PoolItem>>{};
    for (final p in d.open) {
      by.putIfAbsent(topicKey(p.subject, p.year, p.topic), () => []).add(p);
    }
    final keys = by.keys.toList()
      ..sort((a, b) {
        final c = splitTopicKey(a).year.compareTo(splitTopicKey(b).year);
        return c != 0 ? c : a.compareTo(b);
      });
    return [
      for (final k in keys)
        (
          subject: splitTopicKey(k).subject,
          year: splitTopicKey(k).year,
          topic: splitTopicKey(k).topic,
          items: by[k]!,
        ),
    ];
  }

  Widget _section(String text) {
    final t = ThemeTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(top: t.sp('lg'), bottom: t.sp('sm')),
      child: Semantics(
        header: true,
        child: Text(text, style: t.styles['subheading']!),
      ),
    );
  }

  Widget _empty(String text) =>
      Text(text, style: ThemeTokens.of(context).styles['body']!);

  // ---- Learn ----------------------------------------------------------------------------

  List<Widget> _learn(BuildContext context, _StudyData d) {
    final t = ThemeTokens.of(context);
    final s = ServicesScope.of(context);
    final cfg = s.rewardsFor(s.profile.activeChild);
    final progress = _progressData;
    final r = progress.rewards;
    final todayPasses = r.todayDay == s.profile.today ? r.todayPasses : 0;
    final topics = _topics(d);
    final reviseKey = progress.topicToRevise(pool: d.open);
    final next = reviseKey != null
        ? splitTopicKey(reviseKey)
        : (topics.isEmpty
              ? null
              : (
                  subject: topics.first.subject,
                  year: topics.first.year,
                  topic: topics.first.topic,
                ));
    final extra = [
      for (final lp in d.packs)
        if (lp.pack.isExtra) lp,
    ];
    int? lastYear;
    return [
      _mistakesEntry(d),
      Padding(
        padding: EdgeInsets.only(bottom: t.sp('md')),
        child: DsCard(
          id: 'learn.trail',
          semanticLabel: 'Your trail, the next steps to learn',
          onTap: () async {
            final reg = widget.registry;
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TrailScreen(
                  child: widget.child,
                  registry: reg ?? const MiniGameRegistry([]),
                  mode: MiniGameMode.study,
                  showAccuracy: _showAccuracy,
                ),
              ),
            );
            if (mounted) _reload();
          },
          child: Row(
            key: TestIds.trailEntry,
            children: [
              const DsIcon('chevron_right'),
              SizedBox(width: t.sp('sm')),
              Expanded(
                child: Text('Your trail', style: t.styles['subheading']!),
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.only(bottom: t.sp('md')),
        child: DsCard(
          id: 'learn.map',
          semanticLabel: 'Topic map, see where you are',
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  key: TestIds.mapScreen,
                  appBar: AppBar(),
                  body: SafeArea(
                    child: StudyTab(
                      child: widget.child,
                      page: 'map',
                      loaders: widget.loaders,
                    ),
                  ),
                ),
              ),
            );
            if (mounted) _reload();
          },
          child: Row(
            key: TestIds.mapEntry,
            children: [
              const DsIcon('chevron_right'),
              SizedBox(width: t.sp('sm')),
              Expanded(
                child: Text('Topic map', style: t.styles['subheading']!),
              ),
            ],
          ),
        ),
      ),
      if (s.config.examPractice.enabled)
        Padding(
          padding: EdgeInsets.only(bottom: t.sp('md')),
          child: DsCard(
            id: 'learn.exam',
            semanticLabel: 'Exam practice, a timed set with a review',
            onTap: () async {
              final nav = Navigator.of(context);
              await nav.push(
                MaterialPageRoute<void>(
                  builder: (_) => ExamSetupScreen(
                    child: widget.child,
                    open: d.open,
                    packs: d.packs,
                    onPractise: (subject, year, topic) => _practice(
                      d,
                      subject: subject,
                      year: year,
                      topic: topic,
                    ),
                  ),
                ),
              );
              if (mounted) _reload();
            },
            child: Row(
              key: TestIds.examEntry,
              children: [
                const DsIcon('chevron_right'),
                SizedBox(width: t.sp('sm')),
                Expanded(
                  child: Text('Exam practice', style: t.styles['subheading']!),
                ),
              ],
            ),
          ),
        ),
      DsCard(
        id: 'goal.learn',
        child: Column(
          key: TestIds.learnGoal,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Today's goal", style: t.styles['subheading']!),
            SizedBox(height: t.sp('xs')),
            Text(
              '${todayPasses.clamp(0, cfg.dailyGoalItems)} of '
              '${cfg.dailyGoalItems} done',
              style: t.styles['body']!,
            ),
            SizedBox(height: t.sp('sm')),
            DsProgressBar(
              id: 'goal.learn',
              value: (todayPasses / cfg.dailyGoalItems).clamp(0, 1).toDouble(),
              thin: true,
              semanticLabel: "Today's goal",
            ),
          ],
        ),
      ),
      SizedBox(height: t.sp('md')),
      if (next != null)
        DsSuggestedCard(
          id: 'learn',
          eyebrow: 'Try next',
          title: _name(d, next.subject, next.year, next.topic),
          subtitle: reviseKey != null
              ? 'A few to practise again'
              : 'Pick up where you left off',
          actionLabel: 'Study',
          onTap: () => _practice(
            d,
            subject: next.subject,
            year: next.year,
            topic: next.topic,
          ),
        ),
      if (topics.isEmpty) _empty('Topics will show here.'),
      for (final tp in topics) ...[
        if (tp.year != lastYear) _section('Year ${lastYear = tp.year}'),
        Padding(
          padding: EdgeInsets.only(bottom: t.sp('md')),
          child: _topicCard(d, tp),
        ),
      ],
      if (extra.isNotEmpty) ...[
        _section('Extra packs'),
        for (final lp in extra)
          Padding(
            padding: EdgeInsets.only(bottom: t.sp('md')),
            child: DsPackCard(
              id: lp.pack.id,
              title: lp.pack.title,
              fullUnlocked: !lp.previewOnly,
              onTap: () => _practice(
                d,
                subject: lp.pack.subject,
                year: lp.pack.year,
                pool: [
                  for (final p in d.open)
                    if (p.packId == lp.pack.id) p,
                ],
              ),
            ),
          ),
      ],
    ];
  }

  Widget _topicCard(_StudyData d, _Topic tp) {
    final progress = _progressData;
    final key = topicKey(tp.subject, tp.year, tp.topic);
    final r = progress.topics[key] ?? const TopicResult();
    final ids = {for (final p in tp.items) p.id};
    final total = tp.items.length;
    final passed = min(r.passed, total);
    return DsTopicCard(
      id: key,
      title: _name(d, tp.subject, tp.year, tp.topic),
      subject: tp.subject,
      passed: passed,
      total: total,
      mastery: masteryOf(
        passed: passed,
        total: total,
        answers: r.answers,
        correct: r.correct,
      ),
      toRevise: progress.mistakeIds.where(ids.contains).length,
      accuracyPercent: r.accuracy == null ? null : (r.accuracy! * 100).round(),
      showAccuracy: _showAccuracy,
      onLesson: d.lessons[key] == null
          ? null
          : () => _lessonFromCard(d, tp, d.lessons[key]!),
      lessonUpdated:
          d.lessons[key] != null &&
          _lessonState(
            ServicesScope.of(context),
            key,
          ).updatedFor(d.lessons[key]!.version),
      onTap: () =>
          _practice(d, subject: tp.subject, year: tp.year, topic: tp.topic),
    );
  }

  // ---- Map ------------------------------------------------------------------------------

  List<Widget> _map(BuildContext context, _StudyData d) {
    final t = ThemeTokens.of(context);
    final s = ServicesScope.of(context);
    final years = TopicMap.years(d.packs);
    if (years.isEmpty) {
      return [
        Container(
          key: TestIds.mapEmpty,
          child: _empty('The map will show here.'),
        ),
      ];
    }
    final own = widget.child.year;
    final year = years.contains(_mapYear)
        ? _mapYear!
        : (years.contains(own) ? own! : years.first);
    final subjects = TopicMap.subjects(d.packs, year);
    final subject = subjects.contains(_mapSubject)
        ? _mapSubject!
        : subjects.first;
    final nodes = TopicMap.build(
      subject: subject,
      year: year,
      packs: d.packs,
      open: d.open,
      progress: _progressData,
      today: s.profile.today,
      topics: d.topics,
      spaced: s.profile.spacedReview,
    );
    Widget chip(Key key, String label, bool on, VoidCallback tap) => Semantics(
      selected: on,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: tap,
      child: ChoiceChip(
        key: key,
        label: Text(label, style: t.styles['body']!),
        selected: on,
        showCheckmark: true,
        onSelected: (_) => tap(),
      ),
    );
    String cap(String x) => x.isEmpty ? x : x[0].toUpperCase() + x.substring(1);
    return [
      Wrap(
        spacing: t.sp('sm'),
        runSpacing: t.sp('sm'),
        children: [
          for (final sub in subjects)
            chip(
              TestIds.mapSubject(sub),
              cap(sub),
              sub == subject,
              () => setState(() => _mapSubject = sub),
            ),
        ],
      ),
      SizedBox(height: t.sp('sm')),
      Wrap(
        spacing: t.sp('sm'),
        runSpacing: t.sp('sm'),
        children: [
          for (final y in years)
            chip(
              TestIds.mapYear(y),
              y == 0 ? 'Foundation' : 'Year $y',
              y == year,
              () => setState(() => _mapYear = y),
            ),
        ],
      ),
      SizedBox(height: t.sp('lg')),
      if (nodes.isEmpty)
        Container(key: TestIds.mapEmpty, child: _empty('No topics here yet.'))
      else
        TopicMapPath(nodes: nodes, onTap: (n) => _mapSheet(d, n)),
    ];
  }

  Future<void> _mapSheet(_StudyData d, MapNode n) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => TopicMapSheet(
        node: n,
        showAccuracy: _showAccuracy,
        onPractise: () => Navigator.of(sheet).pop('practise'),
        onRevise: () => Navigator.of(sheet).pop('revise'),
        onOther:
            n.openItems.where((p) => p.item.type != ItemType.mcq).length >= 4
            ? () => Navigator.of(sheet).pop('other')
            : null,
      ),
    );
    if (choice == null || !mounted) return;
    await _practice(
      d,
      subject: n.subject,
      year: n.year,
      topic: n.topic,
      pool: choice == 'revise' ? n.reviseItems : null,
      others: choice == 'other',
    );
  }

  // ---- Progress -------------------------------------------------------------------------

  List<Widget> _progress(BuildContext context, _StudyData d) {
    final t = ThemeTokens.of(context);
    final s = ServicesScope.of(context);
    final progress = _progressData;
    final topics = _topics(d);
    final stars = s.config.rewards.starsEnabled;
    return [
      if (stars)
        Row(
          children: [
            DsStatChip(
              id: 'progress.stars',
              icon: 'star',
              value: '${progress.rewards.stars}',
              semanticLabel: '${progress.rewards.stars} stars earned',
            ),
          ],
        ),
      if (s.config.examPractice.enabled && _child.exams.records.isNotEmpty) ...[
        ExamHistoryCard(history: _child.exams),
        SizedBox(height: t.sp('md')),
      ],
      if (topics.isEmpty) _empty('Your progress will show here.'),
      for (final tp in topics) ...[
        SizedBox(height: t.sp('md')),
        _progressCard(d, tp, stars),
      ],
    ];
  }

  Widget _progressCard(_StudyData d, _Topic tp, bool stars) {
    final t = ThemeTokens.of(context);
    final progress = _progressData;
    final key = topicKey(tp.subject, tp.year, tp.topic);
    final r = progress.topics[key] ?? const TopicResult();
    final total = tp.items.length;
    final passed = min(r.passed, total);
    final counts = ReleaseEngine.counts(progress, d.packs, tp.subject, tp.year);
    final earned = progress.rewards.paid.contains('topic:$key');
    final lines = [
      '$passed of $total passed',
      '${total - passed} still to pass',
      counts.notYetOpen > 0
          ? 'Next release: more questions open soon'
          : 'Everything is open',
    ];
    return DsCard(
      id: 'progress.$key',
      semanticLabel: [
        _name(d, tp.subject, tp.year, tp.topic),
        ...lines,
        if (stars && earned) 'star earned',
      ].join(', '),
      child: Column(
        key: TestIds.progressTopic(key),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _name(d, tp.subject, tp.year, tp.topic),
            style: t.styles['heading']!,
          ),
          SizedBox(height: t.sp('sm')),
          DsProgressBar(
            id: 'progress.$key',
            value: total == 0 ? 0 : passed / total,
            semanticLabel:
                '${_name(d, tp.subject, tp.year, tp.topic)} progress',
          ),
          SizedBox(height: t.sp('sm')),
          for (final l in lines)
            Text(l, style: t.styles['caption']!.copyWith(color: t.textMuted)),
          if (_showAccuracy && r.accuracy != null)
            Text(
              '${(r.accuracy! * 100).round()}% correct',
              style: t.styles['caption']!.copyWith(color: t.textMuted),
            ),
          if (stars)
            Padding(
              padding: EdgeInsets.only(top: t.sp('xs')),
              child: DsStatChip(
                id: 'progress.star.$key',
                icon: 'star',
                value: earned ? '1' : '0',
                semanticLabel: earned ? 'Star earned' : 'Star not earned yet',
              ),
            ),
        ],
      ),
    );
  }

  // ---- Revise ---------------------------------------------------------------------------

  List<Widget> _revise(BuildContext context, _StudyData d) {
    final t = ThemeTokens.of(context);
    final mistakes = _progressData.mistakeIds.toSet();
    final byTopic = <String, List<PoolItem>>{};
    for (final p in d.open) {
      if (mistakes.contains(p.id)) {
        byTopic
            .putIfAbsent(topicKey(p.subject, p.year, p.topic), () => [])
            .add(p);
      }
    }
    if (byTopic.isEmpty) {
      return [
        if (_mistakeCount(d) == 0) const MistakesEmpty() else _mistakesEntry(d),
      ];
    }
    final entries = byTopic.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return [
      _mistakesEntry(d),
      for (final e in entries)
        Padding(
          padding: EdgeInsets.only(bottom: t.sp('md')),
          child: DsCard(
            id: 'revise.${e.key}',
            onTap: () {
              final k = splitTopicKey(e.key);
              _practice(
                d,
                subject: k.subject,
                year: k.year,
                topic: k.topic,
                pool: e.value,
              );
            },
            semanticLabel: '${_keyName(d, e.key)}, ${e.value.length} to revise',
            child: Column(
              key: TestIds.reviseTopic(e.key),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_keyName(d, e.key), style: t.styles['heading']!),
                SizedBox(height: t.sp('xs')),
                DsLabelChip(label: '${e.value.length} to revise'),
              ],
            ),
          ),
        ),
    ];
  }
}
