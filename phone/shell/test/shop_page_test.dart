import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_shell/phone_shell.dart';

ShellProduct _product(String id, int coins) => ShellProduct(
  id: id,
  title: id,
  description: '',
  price: '\$1',
  coins: coins,
  owned: false,
);

Widget _shop({
  required bool available,
  List<ShellProduct> products = const [],
}) => MaterialApp(
  home: PhoneShopPage(
    listenable: ValueNotifier(0),
    available: () => available,
    products: () => products,
    buy: (_) async {},
    restore: () {},
    page: (c) => c,
    panel: (c) => Card(child: c),
    barColor: Colors.blue,
    extra: (_) => const [Text('extra')],
  ),
);

void main() {
  testWidgets('a store that is down says so and keeps the game items', (
    t,
  ) async {
    await t.pumpWidget(_shop(available: false));
    expect(find.byKey(const Key('shop.unavailable')), findsOneWidget);
    expect(find.text('extra'), findsOneWidget);
  });

  testWidgets('Remove Ads comes first, then coin packs ascending', (t) async {
    await t.pumpWidget(
      _shop(
        available: true,
        products: [
          _product('big', 500),
          _product('noads', 0),
          _product('small', 100),
        ],
      ),
    );
    final y = [
      for (final id in ['noads', 'small', 'big'])
        t.getTopLeft(find.byKey(Key('shop.buy.$id'))).dy,
    ];
    expect(y, [...y]..sort());
  });
}
