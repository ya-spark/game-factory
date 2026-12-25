import 'dart:async';

import 'package:flutter/material.dart';

import 'package:game_core/engine/engine.dart';

import '../core/config/products.dart';
import '../core/purchase/purchase_service.dart';
import '../core/services.dart';
import 'parent_gate.dart';
import 'test_ids.dart';

/// What a grown-up should know before paying, shown wherever a year is sold.
const String purchaseApprovalTip =
    'Tip: in the Google Play app you can ask for your approval before any '
    'purchase (Settings, then Purchase verification or Family).';

/// The one page that sells a year: what is included, what is free already, the price from the
/// store and Restore. Opened from the parent area, or from a locked topic after the gate.
class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key, required this.product});
  final ProductDef product;

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  StreamSubscription<PurchaseUpdate>? _sub;
  Future<({int topics, int free})>? _counts;
  String? _message;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = ServicesScope.of(context);
    _counts ??=
        s.learning?.topicCounts(widget.product) ??
        Future.value((topics: 0, free: 0));
    _sub ??= s.purchases.updates.listen((u) {
      if (!mounted || u.productId != widget.product.id) return;
      setState(
        () => _message = switch (u.status) {
          PurchaseStatus.pending =>
            'Waiting for approval. The topics open when Google Play confirms.',
          PurchaseStatus.failed => 'The purchase did not go through.',
          PurchaseStatus.canceled => null,
          PurchaseStatus.purchased ||
          PurchaseStatus.restored => 'Thank you. Every topic is now open.',
        },
      );
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ServicesScope.of(context);
    final product = widget.product;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      key: TestIds.unlockScreen,
      appBar: AppBar(title: Text(product.title)),
      body: ListenableBuilder(
        listenable: s.profile,
        builder: (context, _) {
          final owned = s.profile.ownsPack(product.id);
          final note = s.purchases.unavailableMessage;
          final price = s.purchases.priceOf(product.id);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              FutureBuilder<({int topics, int free})>(
                future: _counts,
                builder: (context, snap) {
                  final c = snap.data;
                  if (c == null) return const SizedBox.shrink();
                  return Text(
                    '${c.topics} topics. ${c.free} are free to try.',
                    style: text.titleMedium,
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(product.description),
              const SizedBox(height: 8),
              const Text(
                'A one-time purchase, not a subscription. It covers every player '
                'on this device and can be restored with the same Google account.',
              ),
              const SizedBox(height: 16),
              if (owned)
                const Text('Owned')
              else if (note != null)
                Text(note)
              else
                FilledButton(
                  key: TestIds.yearBuy(product.id),
                  onPressed: price == null
                      ? null
                      : () => buyWithGate(context, s, product.id),
                  child: Text(
                    price == null
                        ? 'Store unavailable right now'
                        : 'Buy once for $price',
                  ),
                ),
              if (note == null)
                TextButton(
                  key: TestIds.unlockRestore,
                  onPressed: () async {
                    final m = await restoreAndReport(s);
                    if (mounted) setState(() => _message = m);
                  },
                  child: const Text('Restore purchases'),
                ),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(_message!),
                ),
              const SizedBox(height: 8),
              Text(purchaseApprovalTip, style: text.bodySmall),
            ],
          );
        },
      ),
    );
  }
}

/// Restores purchases and says what the device now owns.
Future<String> restoreAndReport(Services s) async {
  final learning = s.learning;
  await (learning != null
      ? learning.restorePurchases()
      : s.purchases.restore());
  await s.syncPurchases();
  final owned = [
    for (final p in s.catalog.yearProducts)
      if (s.profile.ownsPack(p.id)) p.title,
  ];
  return owned.isEmpty
      ? 'No earlier purchases found yet.'
      : 'Restored: ${owned.join(', ')}.';
}

/// Asks the grown-up question, then opens the page of the year that holds [pack].
Future<void> openUnlock(BuildContext context, ContentPack pack) async {
  final s = ServicesScope.of(context);
  final product = s.catalog.yearProduct(pack.subject, pack.year);
  if (product == null) return;
  final nav = Navigator.of(context);
  if (!await showParentGate(context, s.parentGate)) return;
  await nav.push(
    MaterialPageRoute<void>(builder: (_) => UnlockScreen(product: product)),
  );
}
