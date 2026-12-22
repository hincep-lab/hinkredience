import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/best_buy.dart';
import 'package:hinkredience/core/sale_dishes.dart';
import 'package:hinkredience/features/kitchen/week_menu_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('jídelníček z akcí: jeden obchod, nakoupit předem, kuchařka', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360 * 2, 1800 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    PriceOffer offer(String chain, String product, int days) => PriceOffer(
      id: '$chain-$product',
      chain: chain,
      product: product,
      price: 50,
      validTo: DateTime(now.year, now.month, now.day + days),
      sourceUrl: '',
      verified: true,
    );
    final candidates = dishesFromSales([
      offer('tesco', 'Vepřová pečeně bez kosti', 1),
      offer('tesco', 'Brambory', 1),
      offer('jip', 'Mleté vepřové maso', 20),
      offer('jip', 'Hovězí plec', 20),
    ], now);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(home: WeekMenuScreen(candidates: candidates)),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'nic nepřetéká');

    await tester.tap(find.byKey(const ValueKey('menu-chain-jip')));
    await tester.pumpAndSettle();
    expect(find.textContaining('nákup: JIP'), findsOneWidget);
    expect(find.textContaining('nakupte nejpozději'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('menu-chain-tesco')));
    await tester.pumpAndSettle();
    expect(find.textContaining('nakupte nejpozději'), findsWidgets);

    // Žádný vlastní recept v nabídce není.
    await tester.tap(find.byKey(const ValueKey('menu-only-cookbook')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Zkuste jiný obchod'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
