import 'package:flutter/material.dart';

import 'shell_types.dart';

/// A product the store returned.
class ShellProduct {
  const ShellProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.coins,
    required this.owned,
  });
  final String id;
  final String title;
  final String description;
  final String price;

  /// Coins in a coin pack; 0 for Remove Ads.
  final int coins;
  final bool owned;
}

/// The shop: Restore, the store's products (Remove Ads first, then coin packs ascending),
/// then the game's own coin items.
class PhoneShopPage extends StatelessWidget {
  const PhoneShopPage({
    super.key,
    required this.listenable,
    required this.available,
    required this.products,
    required this.buy,
    required this.restore,
    required this.page,
    required this.panel,
    required this.barColor,
    required this.extra,
    this.coinIcon,
    this.unavailable,
  });
  final Listenable listenable;
  final bool Function() available;
  final List<ShellProduct> Function() products;
  final Future<void> Function(String productId) buy;
  final VoidCallback restore;
  final Wrap1 page;
  final Wrap1 panel;
  final Color barColor;
  final List<Widget> Function(BuildContext context) extra;

  /// Shown before coin packs.
  final Widget? coinIcon;

  /// Shown while the store has nothing to sell; a plain line when null.
  final Widget Function()? unavailable;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Shop', style: TextStyle(fontWeight: FontWeight.w900)),
      backgroundColor: barColor,
      foregroundColor: Colors.white,
      actions: [
        TextButton(
          key: const Key('shop.restore'),
          onPressed: restore,
          child: const Text('Restore'),
        ),
      ],
    ),
    body: page(
      ListenableBuilder(
        listenable: listenable,
        builder: (context, _) {
          final sorted = [...products()]
            ..sort((a, b) => a.coins.compareTo(b.coins));
          final up = available() && sorted.isNotEmpty;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              if (!up)
                unavailable?.call() ??
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        key: Key('shop.unavailable'),
                        child: Text('Store unavailable right now.'),
                      ),
                    ),
              if (up)
                for (final p in sorted)
                  panel(
                    ListTile(
                      leading: p.coins > 0 ? coinIcon : null,
                      title: Text(p.title),
                      subtitle: Text(p.description),
                      trailing: p.owned
                          ? const Chip(label: Text('Owned'))
                          : FilledButton(
                              key: Key('shop.buy.${p.id}'),
                              onPressed: () => buy(p.id),
                              child: Text(p.price),
                            ),
                    ),
                  ),
              ...extra(context),
            ],
          );
        },
      ),
    ),
  );
}
