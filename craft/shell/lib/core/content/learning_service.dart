import 'package:flutter/services.dart' show rootBundle;

import 'package:game_core/engine/engine.dart';

import '../clock.dart';
import '../config/app_config.dart';
import '../config/products.dart';
import '../profile/profile_store.dart';
import '../purchase/purchase_service.dart';
import 'connectivity_probe.dart';

/// Glue between the content repository, the child profiles and purchases. UI calls this, never
/// the sources directly.
class LearningService {
  LearningService({
    required this.config,
    required this.profile,
    required this.repository,
    required this.connectivity,
    required this.purchases,
    this.catalog = const ProductCatalog([]),
    Clock? clock,
  }) : _clock = clock ?? DateTime.now;

  final ContentConfig config;
  final ProfileStore profile;
  final ContentRepository repository;
  final ConnectivityProbe connectivity;
  final PurchaseService purchases;

  /// The products of this app: says which topics need a purchase.
  final ProductCatalog catalog;
  final Clock _clock;

  /// Every pack, read once: a year product has too many to read again for each screen.
  Future<List<LoadedPack>>? _all;

  DownloadSettings get downloadSettings =>
      config.downloadSettings(wifiOnly: profile.data.downloadWifiOnly);

  /// The local date as a day number. Uses the profile's guarded clock.
  int get today => profile.today;

  /// Silent update check at most once a day. Never throws.
  Future<void> checkForUpdates() async {
    try {
      await repository.checkOnLaunch(
        _clock(),
        connection: await connectivity.current(),
        settings: downloadSettings,
      );
      _all = null;
      await purchases.registerExtraProducts(await repository.productIds());
    } on Object {
      // silent: the app works offline from the built-in content
    }
  }

  Future<List<LoadedPack>> _everyPack() => _all ??= () async {
    return [
      for (final l in await repository.loadAllForPlay())
        LoadedPack(l.pack, previewOnly: l.previewOnly),
    ];
  }();

  bool _isLocked(ContentPack p) =>
      !p.isExtra &&
      catalog.isLocked(p.subject, p.year, p.topic, owns: profile.ownsPack);

  /// The packs this device may play: locked topics of a year on sale are left out.
  Future<List<LoadedPack>> _loaded() async => [
    for (final l in await _everyPack())
      if (!_isLocked(l.pack)) l,
  ];

  /// The topics that wait for a purchase, in teaching order, for the locked rows.
  Future<List<LoadedPack>> lockedPacks() async {
    final locked = [
      for (final l in await _everyPack())
        if (_isLocked(l.pack)) l,
    ];
    return _inTeachingOrder(locked);
  }

  /// How many topics a year product holds, and how many of them are free.
  Future<({int topics, int free})> topicCounts(ProductDef product) async {
    var topics = 0;
    var free = 0;
    for (final l in await _everyPack()) {
      final p = l.pack;
      if (p.isExtra || p.subject != product.subject || p.year != product.year) {
        continue;
      }
      topics++;
      if (product.freeTopics.contains(p.topic)) free++;
    }
    return (topics: topics, free: free);
  }

  Future<List<LoadedPack>> _inTeachingOrder(List<LoadedPack> packs) async {
    Topics topics;
    try {
      topics = Topics.parse(
        await rootBundle.loadString('assets/content/topics.yaml'),
      );
    } on Object {
      return packs;
    }
    int rank(ContentPack p) {
      final i = topics.orderFor(p.subject, p.year).indexOf(p.topic);
      return i < 0 ? 1 << 20 : i;
    }

    return packs..sort((a, b) {
      final y = a.pack.year.compareTo(b.pack.year);
      if (y != 0) return y;
      final s = a.pack.subject.compareTo(b.pack.subject);
      return s != 0 ? s : rank(a.pack).compareTo(rank(b.pack));
    });
  }

  /// Every built-in item on this device is open; locked topics are not among the packs.
  List<PoolItem> _open(
    List<LoadedPack> packs,
    ChildProgress progress,
    SkillMap skills,
  ) => OpenItems.compute(packs, progress, fullUnlock: true, skills: skills);

  /// Year levels the built-in content covers (0 = Foundation), lowest first. The year picker
  /// offers these, so each app lists only its own years. Empty when the content cannot be read.
  Future<List<int>> contentYears() async {
    try {
      final packs = await repository.builtIn.listPacks();
      return ({for (final p in packs) p.year}.toList()..sort());
    } on Object {
      return const [];
    }
  }

  /// Every pack ready to play (a round needs them for the topic bonus).
  Future<List<LoadedPack>> loadedPacks() => _loaded();

  SkillMap? _skills;

  /// The rungs of the trail, from the bundled `assets/content/skills.yaml` with the topic order
  /// from `topics.yaml`. Empty when the app bundles neither (the app then has no trail).
  Future<SkillMap> skills() async {
    final cached = _skills;
    if (cached != null) return cached;
    SkillMap map;
    try {
      final topics = Topics.parse(
        await rootBundle.loadString('assets/content/topics.yaml'),
      );
      map = SkillMap.parse(
        await rootBundle.loadString('assets/content/skills.yaml'),
        topics,
      );
    } on Object {
      map = SkillMap.empty;
    }
    return _skills = map;
  }

  /// The advance rule for a child of [year] (see [SkillRules.forYear]).
  SkillRules rulesFor(int? year) => SkillRules.forYear(year);

  /// Items this child can open now. Each carries its skill key when the app has skills. A child
  /// whose progress predates skills gets starting evidence from the saved item results, once.
  Future<List<PoolItem>> openItems(String childId) async {
    final child = profile.children.firstWhere((c) => c.id == childId);
    final map = await skills();
    final packs = await _loaded();
    if (!map.isEmpty &&
        child.progress.skills.isEmpty &&
        child.progress.items.isNotEmpty) {
      final moved = migrateToSkills(
        child.progress,
        _open(packs, child.progress, map),
        rulesFor(child.year),
      );
      if (!identical(moved, child.progress)) {
        await profile.setChildProgress(childId, moved);
        return openItems(childId);
      }
    }
    return _open(packs, child.progress, map);
  }

  /// Records one answer for a child.
  Future<void> recordAnswer(
    String childId,
    PoolItem item, {
    required bool correct,
  }) async {
    final child = profile.children.firstWhere((c) => c.id == childId);
    await profile.setChildProgress(
      childId,
      child.progress.record(
        item,
        correct: correct,
        rules: rulesFor(child.year),
      ),
    );
  }

  // ---- parent area --------------------------------------------------------

  /// Packs for the parent area: the child's year only, or every year.
  Future<List<CatalogPack>> packsFor(
    int? year, {
    bool allYears = false,
  }) async => [
    for (final c in await repository.catalog())
      if (c.isExtra &&
          c.entry.isLive &&
          (allYears || year == null || c.entry.year == year))
        c,
  ];

  /// Live year bundles for the parent area: the child's year only, or every year.
  Future<List<BundleEntry>> bundlesFor(
    int? year, {
    bool allYears = false,
  }) async => [
    for (final b in await repository.bundles())
      if (b.isLive && (allYears || year == null || b.year == year)) b,
  ];

  /// Owned through its own product or a bundle that lists it.
  bool owns(CatalogPack c) => repository.owns(c.entry);

  bool ownsBundle(BundleEntry b) => profile.ownsPack(b.productId);

  Future<DownloadResult> downloadPreview(CatalogPack c) async {
    final r = await repository.download(
      c,
      PackPart.preview,
      connection: await connectivity.current(),
    );
    _all = null;
    return r;
  }

  /// Full pack download. Returns `needsParentApproval` on mobile data above the size limit;
  /// call again with `parentApproved: true` after the grown-up agrees.
  Future<DownloadResult> downloadFull(
    CatalogPack c, {
    bool parentApproved = false,
  }) async {
    final r = await repository.download(
      c,
      PackPart.full,
      connection: await connectivity.current(),
      settings: downloadSettings,
      parentApproved: parentApproved,
    );
    _all = null;
    return r;
  }

  /// Starts the purchase (the caller has already passed the parent gate).
  Future<void> buy(String productId) => purchases.buy(productId);

  /// Restore. The products named in the index are registered first, so what Play returns is
  /// checked against the current index: an owned id that is not in the index has no effect, and
  /// a bundle restores every pack it lists.
  Future<void> restorePurchases() async {
    try {
      await purchases.registerExtraProducts(await repository.productIds());
    } on Object {
      // restore still runs without the index
    }
    await purchases.restore();
  }
}
