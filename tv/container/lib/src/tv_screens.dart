import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../core/profile/profile_store.dart';
import '../core/services.dart';
import 'quick_quiz.dart';
import 'tv_config.dart';
import 'tv_content.dart';
import 'tv_ids.dart';
import 'tv_kit.dart';
import 'tv_play.dart';

Future<void> _push(BuildContext context, Widget page) =>
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

/// Rebuilds when the player's data changes (a best score, a setting).
class WithProfile extends StatelessWidget {
  const WithProfile({super.key, required this.builder});
  final Widget Function(BuildContext context, ProfileStore profile) builder;

  @override
  Widget build(BuildContext context) {
    final p = ServicesScope.of(context).profile;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) => builder(context, p),
    );
  }
}

/// The first page: one game with a Play button, or the shelf of games, or the subjects of the chosen year.
class TvHome extends StatelessWidget {
  const TvHome({super.key, required this.config, required this.content});
  final TvAppConfig config;
  final TvContent content;

  @override
  Widget build(BuildContext context) => WithProfile(
    builder: (context, p) {
      if (config.isLearning) {
        final y = p.data.year;
        final years = config.years!;
        if (y == null || y < years.first || y > years.last) {
          return YearsPage(config: config, first: true);
        }
        return _LearningHome(config: config, content: content, year: y);
      }
      return config.games.entries.length == 1
          ? _single(context, p)
          : _shelf(context, p);
    },
  );

  Widget _settings(BuildContext context) => TvAction(
    key: TvIds.settings,
    label: 'Settings',
    icon: Icons.settings,
    onPress: () => _push(context, SettingsPage(config: config)),
  );

  Widget _single(BuildContext context, ProfileStore p) {
    final g = config.games.entries.single.game;
    final theme = Theme.of(context);
    final best = p.bestOf(g.id);
    return TvPage(
      key: TvIds.home,
      title: '',
      actions: [_settings(context)],
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 48,
          children: [
            SizedBox.square(dimension: 260, child: TvArt(g.id, label: g.title)),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [
                Text(
                  config.title,
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  best > 0 ? 'Best score $best' : 'Press OK to play',
                  style: theme.textTheme.titleLarge,
                ),
                FilledButton.icon(
                  key: TvIds.play,
                  onPressed: () => playStandalone(context, g),
                  icon: const Icon(Icons.play_arrow_rounded, size: 34),
                  label: const Text('Play'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(260, 68),
                    textStyle: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _shelf(BuildContext context, ProfileStore p) => TvPage(
    key: TvIds.home,
    title: config.title,
    subtitle: 'Pick a game',
    actions: [_settings(context)],
    child: TvGrid(
      columns: config.games.entries.length <= 6 ? 3 : 4,
      children: [
        for (final (i, e) in config.games.entries.indexed)
          _first(
            i == 0,
            TvTile(
              key: TvIds.game(e.game.id),
              art: e.game.id,
              label: e.game.title,
              note: p.bestOf(e.game.id) > 0
                  ? 'Best ${p.bestOf(e.game.id)}'
                  : ' ',
              onPress: () => playStandalone(context, e.game),
            ),
          ),
      ],
    ),
  );
}

Widget _first(bool first, Widget child) =>
    first ? RemoteFirst(child: child) : child;

/// Which school year: the first thing a learning app asks, and later from its home page.
class YearsPage extends StatelessWidget {
  const YearsPage({super.key, required this.config, this.first = false});
  final TvAppConfig config;

  /// Shown instead of the home page (nothing chosen yet).
  final bool first;

  @override
  Widget build(BuildContext context) {
    final p = ServicesScope.of(context).profile;
    final years = config.years!;
    return TvPage(
      key: TvIds.yearsScreen,
      title: first ? 'Welcome to ${config.title}' : 'School year',
      subtitle: 'Which school year are you in?',
      child: TvGrid(
        columns: 4,
        height: 110,
        children: [
          for (var y = years.first; y <= years.last; y++)
            _first(
              y == (p.data.year ?? years.first),
              TvTile(
                key: TvIds.year(y),
                compact: true,
                icon: p.data.year == y ? Icons.check_circle : Icons.school,
                label: yearName(y),
                onPress: () {
                  p.update((d) => d.copyWith(year: y));
                  if (!first) Navigator.of(context).pop();
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Waits for a year's questions; a failed read offers another try instead of an empty page.
class WithYear extends StatefulWidget {
  const WithYear({
    super.key,
    required this.content,
    required this.year,
    required this.title,
    required this.builder,
  });
  final TvContent content;
  final int year;
  final String title;
  final Widget Function(BuildContext context, YearContent content) builder;

  @override
  State<WithYear> createState() => _WithYearState();
}

class _WithYearState extends State<WithYear> {
  late Future<YearContent> _f = widget.content.year(widget.year);

  @override
  void didUpdateWidget(WithYear old) {
    super.didUpdateWidget(old);
    if (old.year != widget.year) _f = widget.content.year(widget.year);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _f,
    builder: (context, snap) {
      final c = snap.data;
      if (c != null && c.year == widget.year) return widget.builder(context, c);
      return TvPage(
        title: widget.title,
        child: Center(
          child: snap.hasError
              ? FilledButton(
                  key: TvIds.retry,
                  onPressed: () =>
                      setState(() => _f = widget.content.year(widget.year)),
                  child: const Text('The questions did not load. Try again'),
                )
              : const CircularProgressIndicator(),
        ),
      );
    },
  );
}

class _LearningHome extends StatelessWidget {
  const _LearningHome({
    required this.config,
    required this.content,
    required this.year,
  });
  final TvAppConfig config;
  final TvContent content;
  final int year;

  @override
  Widget build(BuildContext context) => WithYear(
    content: content,
    year: year,
    title: config.title,
    builder: (context, c) => TvPage(
      key: TvIds.home,
      title: config.title,
      subtitle: '${yearName(year)}  ·  Pick a subject',
      actions: [
        TvAction(
          key: TvIds.changeYear,
          label: 'Change year',
          icon: Icons.school,
          onPress: () => _push(context, YearsPage(config: config)),
        ),
        TvAction(
          key: TvIds.settings,
          label: 'Settings',
          icon: Icons.settings,
          onPress: () => _push(context, SettingsPage(config: config)),
        ),
      ],
      child: WithProfile(
        builder: (context, p) => TvGrid(
          columns: 3,
          height: 280,
          children: [
            for (final (i, s) in c.subjects.indexed)
              _first(
                i == 0,
                TvTile(
                  key: TvIds.subject(s),
                  art: s,
                  label: subjectName(s),
                  note: _done(c, s, p),
                  onPress: () => _push(
                    context,
                    SubjectPage(
                      config: config,
                      content: content,
                      data: c,
                      subject: s,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  static String _done(YearContent c, String subject, ProfileStore p) {
    final nodes = c.topicsOf(subject, p.progress, p.today);
    final started = nodes.where((n) => n.passed > 0).length;
    return started == 0
        ? '${nodes.length} topics'
        : '$started of ${nodes.length} topics started';
  }
}

/// The topics of one subject, in the order they are taught, and a round with all of them.
class SubjectPage extends StatelessWidget {
  const SubjectPage({
    super.key,
    required this.config,
    required this.content,
    required this.data,
    required this.subject,
  });
  final TvAppConfig config;
  final TvContent content;
  final YearContent data;
  final String subject;

  void _activities(BuildContext context, String title, String? topic) => _push(
    context,
    ActivityPage(
      config: config,
      content: content,
      data: data,
      subject: subject,
      topic: topic,
      title: title,
    ),
  );

  @override
  Widget build(BuildContext context) => TvPage(
    key: TvIds.subjectScreen,
    title: subjectName(subject),
    subtitle: '${yearName(data.year)}  ·  Pick a topic',
    child: WithProfile(
      builder: (context, p) => TvGrid(
        columns: 3,
        height: 96,
        children: [
          TvTile(
            key: TvIds.mixed,
            compact: true,
            icon: Icons.shuffle,
            label: 'All topics',
            note: 'A bit of everything',
            onPress: () => _activities(context, 'All topics', null),
          ),
          for (final n in data.topicsOf(subject, p.progress, p.today))
            TvTile(
              key: TvIds.topic(n.topic),
              compact: true,
              icon: n.state == MapNodeState.mastered
                  ? Icons.star_rounded
                  : Icons.menu_book_rounded,
              label: n.name,
              note: n.passed == 0
                  ? '${n.total} questions'
                  : '${n.passed} of ${n.total}  ·  ${n.stateLabel}',
              progress: n.total == 0 ? null : n.passed / n.total,
              onPress: () => _activities(context, n.name, n.topic),
            ),
        ],
      ),
    ),
  );
}

/// What to do with a topic: its lesson, then the games that have enough questions for it.
class ActivityPage extends StatefulWidget {
  const ActivityPage({
    super.key,
    required this.config,
    required this.content,
    required this.data,
    required this.subject,
    required this.topic,
    required this.title,
  });
  final TvAppConfig config;
  final TvContent content;
  final YearContent data;
  final String subject;
  final String? topic;
  final String title;

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  late final Future<Lesson?> _lesson = widget.topic == null
      ? Future.value()
      : widget.content.lesson(widget.data, widget.subject, widget.topic!);

  late final List<MiniGame> _games = _offers();

  /// The games of the app with enough questions here, in menu order.
  List<MiniGame> _offers() {
    final open = [
      for (final p in widget.data.open)
        if (widget.topic == null || p.topic == widget.topic) p,
    ];
    final ok = {
      for (final mode in MiniGameMode.values)
        for (final o in widget.config.games.offers(
          open: open,
          subject: widget.subject,
          year: widget.data.year,
          mode: mode,
          unlocked: {for (final e in widget.config.games.entries) e.game.id},
        ))
          o.game.id,
    };
    return [
      for (final e in widget.config.games.entries)
        if (ok.contains(e.game.id)) e.game,
    ];
  }

  Future<void> _play(MiniGame g, {int count = 10}) => playRound(
    context,
    g,
    content: widget.data,
    subject: widget.subject,
    topic: widget.topic,
    count: count,
  );

  Future<void> _openLesson(Lesson lesson) async {
    final count = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (page) => LessonScreen(
          lesson: lesson,
          skipLabel: 'Close lesson',
          onSkip: () => Navigator.pop(page),
          onTry: (n) => Navigator.pop(page, n),
        ),
      ),
    );
    if (count == null || !mounted) return;
    if (_games.any((g) => g.id == quickQuizId)) {
      await _play(tvQuickQuizGame, count: count);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _lesson,
    builder: (context, snap) {
      final lesson = snap.data;
      return TvPage(
        key: TvIds.activityScreen,
        title: widget.title,
        subtitle:
            '${subjectName(widget.subject)}  ·  ${yearName(widget.data.year)}',
        child: WithProfile(
          builder: (context, p) => TvGrid(
            children: [
              if (lesson != null)
                TvTile(
                  key: TvIds.lesson,
                  icon: Icons.menu_book_rounded,
                  label: 'Lesson',
                  note: 'Learn it first',
                  onPress: () => _openLesson(lesson),
                ),
              for (final g in _games)
                TvTile(
                  key: TvIds.game(g.id),
                  art: g.id,
                  label: g.title,
                  note: p.bestOf(g.id) > 0 ? 'Best ${p.bestOf(g.id)}' : ' ',
                  onPress: () => _play(g),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Sound, voice and motion. Every press changes one thing and it is saved at once.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.config});
  final TvAppConfig config;

  static const _volumes = [0.25, 0.5, 0.75, 1.0];

  @override
  Widget build(BuildContext context) => WithProfile(
    builder: (context, p) {
      final d = p.data;
      Widget row(
        String id,
        IconData icon,
        String label,
        String value,
        ProfileData Function(ProfileData d) change,
      ) => TvTile(
        key: TvIds.setting(id),
        compact: true,
        icon: icon,
        label: label,
        note: value,
        onPress: () => p.update(change),
      );
      String onOff(bool v) => v ? 'On' : 'Off';
      final music = d.ambience != 'off';
      return TvPage(
        key: TvIds.settingsScreen,
        title: 'Settings',
        subtitle: 'Press OK to change',
        child: TvGrid(
          columns: 2,
          height: 88,
          children: [
            row(
              'sound',
              d.soundOn ? Icons.volume_up : Icons.volume_off,
              'Sound',
              onOff(d.soundOn),
              (d) => d.copyWith(soundOn: !d.soundOn),
            ),
            row(
              'volume',
              Icons.tune,
              'Volume',
              '${(d.masterVolume * 100).round()}%',
              (d) => d.copyWith(
                masterVolume: _volumes.firstWhere(
                  (v) => v > d.masterVolume + 0.01,
                  orElse: () => _volumes.first,
                ),
              ),
            ),
            row(
              'music',
              music ? Icons.music_note : Icons.music_off,
              'Background sound',
              onOff(music),
              (d) => d.copyWith(ambience: music ? 'off' : 'morning_birds'),
            ),
            row(
              'motion',
              Icons.animation,
              'Less movement',
              onOff(d.reduceMotion),
              (d) => d.copyWith(reduceMotion: !d.reduceMotion),
            ),
            row(
              'voice',
              Icons.record_voice_over,
              'Voice',
              onOff(d.voiceOn),
              (d) => d.copyWith(voiceOn: !d.voiceOn),
            ),
            if (config.isLearning)
              row(
                'read_aloud',
                Icons.hearing,
                'Read each question aloud',
                onOff(d.readAloud),
                (d) => d.copyWith(readAloud: !d.readAloud),
              ),
            SizedBox(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Active Mind Craft\n${config.title} ${config.version}\n'
                  'Your scores stay on this TV.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
