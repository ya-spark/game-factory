import 'package:yaml/yaml.dart';

enum ProductType { consumable, nonConsumable }

/// Extra learning packs are non-consumable products `pack_<id>`, listed in the content index.
const String packProductPrefix = 'pack_';

/// Year bundles are non-consumables `bundle_<year>_<id>` that own every pack they list.
const String bundleProductPrefix = 'bundle_';

bool isExtraProductId(String id) =>
    id.startsWith(packProductPrefix) || id.startsWith(bundleProductPrefix);

/// One entry of `products.yaml`.
class ProductDef {
  const ProductDef({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    this.coins = 0,
    this.grants,
    this.subject,
    this.year,
    this.freeTopics = const {},
  });

  final String id;
  final ProductType type;
  final String title;
  final String description;
  final int coins;

  /// Special entitlement, e.g. `remove_ads`.
  final String? grants;

  /// A year product sells one subject of one year: the topics of [subject] and [year] that are
  /// not in [freeTopics] stay locked until it is owned. Only years on sale are listed in
  /// products.yaml; every other subject and year is open to all.
  final String? subject;
  final int? year;
  final Set<String> freeTopics;

  bool get isYearProduct => subject != null && year != null;

  static const String removeAdsGrant = 'remove_ads_all';

  /// Full Unlock: opens all built-in learning content.
  static const String unlockFullGrant = 'unlock_full';

  /// Retired Play product id (a deleted id cannot be reused). Still counts as owned.
  static const String legacyRemoveAdsId = 'remove_ads';
}

class ProductCatalog {
  const ProductCatalog(this.products);

  final List<ProductDef> products;

  ProductDef? byId(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Set<String> get ids => {for (final p in products) p.id};

  /// The year products on sale, in file order.
  List<ProductDef> get yearProducts => [
    for (final p in products)
      if (p.isYearProduct) p,
  ];

  ProductDef? yearProduct(String subject, int year) {
    for (final p in yearProducts) {
      if (p.subject == subject && p.year == year) return p;
    }
    return null;
  }

  /// True when this topic needs a purchase that [owns] does not confirm.
  bool isLocked(
    String subject,
    int year,
    String topic, {
    required bool Function(String productId) owns,
  }) {
    final p = yearProduct(subject, year);
    return p != null && !p.freeTopics.contains(topic) && !owns(p.id);
  }

  factory ProductCatalog.fromYamlString(String source) {
    final root = loadYaml(source) as YamlMap;
    final list = (root['products'] as YamlList?) ?? YamlList();
    return ProductCatalog([
      for (final e in list.cast<YamlMap>())
        ProductDef(
          id: e['id'] as String,
          type: switch (e['type']) {
            'consumable' => ProductType.consumable,
            'non_consumable' => ProductType.nonConsumable,
            final t => throw FormatException('Unknown product type: $t'),
          },
          title: e['title'] as String,
          description: (e['description'] as String?) ?? '',
          coins: (e['coins'] as int?) ?? 0,
          grants: e['grants'] as String?,
          subject: e['subject'] as String?,
          year: e['year'] as int?,
          freeTopics: {...?(e['free_topics'] as YamlList?)?.cast<String>()},
        ),
    ]);
  }
}
