import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:hinkredience/core/app_theme.dart';
import 'package:hinkredience/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/best_buy.dart';
import 'package:hinkredience/core/sale_dishes.dart';
import 'package:hinkredience/features/kitchen/week_menu_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Skutečná písma, aby šel snímek přečíst (jinak jsou místo textu čtverečky).
Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (root == null || !dir.existsSync()) return;
  for (final (family, name) in const [
    ('Roboto', 'Roboto-Regular.ttf'),
    ('MaterialIcons', 'MaterialIcons-Regular.otf'),
  ]) {
    final file = File('${dir.path}/$name');
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

/// Snímek do build/screenshots (v CI se nahraje jako artefakt).
Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/screenshots/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(_loadFonts);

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
    final shot = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: RepaintBoundary(
          key: shot,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark(),
            home: WeekMenuScreen(candidates: candidates),
          ),
        ),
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
    await _shot(tester, shot, 'jidelnicek-z-akci');

    // Žádný vlastní recept v nabídce není.
    await tester.tap(find.byKey(const ValueKey('menu-only-cookbook')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Zkuste jiný obchod'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
