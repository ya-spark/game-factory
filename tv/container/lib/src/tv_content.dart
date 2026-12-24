import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:game_core/engine/engine.dart';

/// One school year, read from the app's own files (no network).
class YearContent {
  YearContent({required this.year, required this.packs, required this.topics})
    : open = OpenItems.compute(packs, const ChildProgress(), fullUnlock: true);

  final int year;
  final List<LoadedPack> packs;
  final Topics? topics;

  /// Every question of the year: nothing is locked on TV.
  final List<PoolItem> open;

  List<String> get subjects => TopicMap.subjects(packs, year);

  List<MapNode> topicsOf(String subject, ChildProgress progress, int today) =>
      TopicMap.build(
        subject: subject,
        year: year,
        packs: packs,
        open: open,
        progress: progress,
        today: today,
        topics: topics,
      );
}

/// The questions and lessons bundled in a learning app (`assets/content`). A TV has little memory, so only the chosen
/// year is kept.
class TvContent {
  TvContent({AssetLoader? loader}) : _load = loader ?? _fromBundle;

  final AssetLoader _load;
  ContentRepository? _repo;
  int? _year;
  Future<YearContent>? _content;
  Future<Topics?>? _topics;

  static Future<Uint8List?> _fromBundle(String path) async {
    try {
      final d = await rootBundle.load(path);
      return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
    } on Object {
      return null; // not in this app
    }
  }

  Future<YearContent> year(int year) {
    if (_year == year && _content != null) return _content!;
    _year = year;
    final repo = _repo = ContentRepository(
      builtIn: BuiltInContentSource(_load, appId: 'tv'),
      isOwned: (_) => false,
    );
    return _content = _read(repo, year).catchError((Object e, StackTrace st) {
      _content = null; // tried again the next time the year is opened
      Error.throwWithStackTrace(e, st);
    });
  }

  Future<YearContent> _read(ContentRepository repo, int year) async {
    final packs = await repo.loadAllForPlay(where: (e) => e.year == year);
    return YearContent(
      year: year,
      topics: await (_topics ??= _readTopics()),
      packs: [
        for (final p in packs) LoadedPack(p.pack, previewOnly: p.previewOnly),
      ],
    );
  }

  Future<Topics?> _readTopics() async {
    final b = await _load('assets/content/topics.yaml');
    return b == null ? null : Topics.parse(utf8.decode(b));
  }

  /// The lesson of a topic, or null when it has none.
  Future<Lesson?> lesson(YearContent c, String subject, String topic) async {
    for (final lp in c.packs) {
      if (lp.pack.subject != subject || lp.pack.topic != topic) continue;
      final l = await _repo?.lessonFor(lp.pack.id);
      if (l != null) return l;
    }
    return null;
  }
}
