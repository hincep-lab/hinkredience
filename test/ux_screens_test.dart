// Snímky vaření, nákupu a chatu s Hinkulínem se skutečnými písmy; na malém
// telefonu a s velkým písmem zároveň hlídají, že nic nepřetéká.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/app_config.dart';
import 'package:hinkredience/app/kitchen_providers.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/app_theme.dart';
import 'package:hinkredience/core/best_buy.dart';
import 'package:hinkredience/core/cooking_services.dart';
import 'package:hinkredience/core/material.dart';
import 'package:hinkredience/core/sale_dishes.dart';
import 'package:hinkredience/core/screen_wake.dart';
import 'package:hinkredience/data/docs_repository.dart';
import 'package:hinkredience/data/kitchen_docs.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/data/recipe_repository.dart';
import 'package:hinkredience/features/cooking/cooking_screen.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_chat.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_player.dart';
import 'package:hinkredience/features/kitchen/shopping_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File(f);
      if (!file.existsSync()) continue;
      final bytes = file.readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('Roboto', [
    for (final w in const ['Regular', 'Medium', 'Bold'])
      'assets/fonts/Roboto-$w.ttf',
  ]);
  await load('NotoSerifHome', ['assets/fonts/NotoSerifHome-Bold.ttf']);
  final root = Platform.environment['FLUTTER_ROOT'];
  await load('MaterialIcons', [
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

class _Recipes implements RecipeRepository {
  _Recipes(this.recipe);
  final Recipe recipe;

  @override
  Future<Recipe?> getById(String id) async => id == recipe.id ? recipe : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Docs implements DocsRepository {
  CookingSession? saved;
  int _serial = 0;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<CookingSession>> diary({String? recipeId}) async => const [];

  @override
  Future<CookingSession?> session(String id) async => saved;

  @override
  Future<CookingSession?> openSession() async => saved;

  @override
  Future<CookingSession> saveSession(CookingSession updated) async =>
      saved = updated;

  @override
  String newId() => 'ux-${++_serial}';

  @override
  DateTime now() => DateTime.now().toUtc();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Quiet implements Speaker, VoiceInput {
  @override
  Future<void> say(String text) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<bool> listen(void Function(String words) onWords) async => false;
}

class _KeepAwake implements ScreenWake {
  @override
  Future<void> keepOn(bool on) async {}
}

class _Offers extends PriceOffersNotifier {
  _Offers(this.offers);
  final List<PriceOffer> offers;

  @override
  Future<List<PriceOffer>> build() async => offers;
}

PriceOffer _offer(String chain, String product, double price) {
  final now = DateTime.now();
  return PriceOffer(
    id: '$chain-$product',
    chain: chain,
    product: product,
    price: price,
    validTo: DateTime(now.year, now.month, now.day + 2),
    sourceUrl: '',
    verified: true,
  );
}

List<Recipe> _cookbook() {
  var n = 0;
  final now = DateTime.now();
  return [
    for (final dish in allSaleDishes)
      dishToRecipe(dish, newId: () => 'id${n++}', now: now),
  ];
}

Future<_Docs> _show(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(412, 891),
  double textScale = 1,
  List<Recipe> recipes = const [],
  List<PriceOffer> offers = const [],
  ShoppingList? list,
  List<ShoppingItem> items = const [],
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'servings.default': 4});
  final prefs = await SharedPreferences.getInstance();
  final docs = _Docs();
  final quiet = _Quiet();
  await tester.pumpWidget(
    RepaintBoundary(
      key: const Key('shot'),
      child: ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appConfigProvider.overrideWithValue(AppConfig.load(prefs)),
          recipeRepositoryProvider.overrideWith(
            (ref) async => _Recipes(recipes.first),
          ),
          docsRepositoryProvider.overrideWith((ref) async => docs),
          allRecipesProvider.overrideWith((ref) => Stream.value(recipes)),
          recipeProvider.overrideWith(
            (ref, id) =>
                AsyncData(recipes.where((r) => r.id == id).firstOrNull),
          ),
          diaryReminderProvider.overrideWith((ref, id) => null),
          speakerProvider.overrideWithValue(quiet),
          voiceInputProvider.overrideWithValue(quiet),
          screenWakeProvider.overrideWithValue(_KeepAwake()),
          priceServiceProvider.overrideWithValue(null),
          priceOffersProvider.overrideWith(() => _Offers(offers)),
          shoppingListProvider.overrideWith((ref, id) => Stream.value(list)),
          shoppingItemsProvider.overrideWith((ref, id) => Stream.value(items)),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: child,
        ),
      ),
    ),
  );
  await _settle(tester);
  return docs;
}

/// Obrázky a animace se dekódují mimo falešný čas testu.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _save(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('shot')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/screenshots/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// Chat se v aplikaci otevírá až nad načtenou kuchařkou.
class _ChatWhenReady extends ConsumerWidget {
  const _ChatWhenReady();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(recipesProvider).hasValue
      ? const HinkulinChatSheet()
      : const SizedBox();
}

void main() {
  setUpAll(_loadFonts);

  final roast = Recipe(
    id: 'peceně',
    title: 'Vepřová pečeně na česneku',
    category: 'Vepřové maso',
    servings: 4,
    ingredients: const [
      Ingredient(id: 'i1', name: 'Vepřová pečeně', quantity: 800, unit: 'g'),
      Ingredient(id: 'i2', name: 'Česnek', quantity: 4, unit: 'stroužky'),
    ],
    steps: const [
      RecipeStep(
        id: 's1',
        instruction: 'Vepřovou pečeni osolte, okmínujte a potřete česnekem.',
      ),
      RecipeStep(
        id: 's2',
        instruction: 'Pečte přikryté v troubě, občas podlijte vodou.',
        durationMinutes: 90,
        temperatureC: 160,
      ),
      RecipeStep(id: 's3', instruction: 'Odkryjte a dopečte dozlatova.'),
    ],
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  for (final (name, size, scale) in [
    ('cooking_s24_ultra', const Size(412, 891), 1.0),
    ('cooking_small', const Size(320, 640), 1.0),
    ('cooking_big_text', const Size(360, 780), 1.6),
  ]) {
    testWidgets('vaření: velká tlačítka, přejetí prstem ($name)', (
      tester,
    ) async {
      final docs = await _show(
        tester,
        size: size,
        textScale: scale,
        recipes: [roast],
        child: CookingScreen(recipeId: roast.id),
      );
      expect(find.text('Krok 1 z 3'), findsOneWidget);
      // Tlačítka dole mají aspoň 76 bodů na výšku.
      final next = find.widgetWithText(FilledButton, 'Další krok');
      expect(tester.getSize(next).height, greaterThanOrEqualTo(76));
      // Přejetí doleva = další krok, doprava = zpátky.
      final area = find.byKey(const Key('cooking-swipe'));
      await tester.fling(area, const Offset(-250, 0), 1200);
      await _settle(tester);
      expect(docs.saved?.stepIndex, 1);
      await tester.fling(area, const Offset(250, 0), 1200);
      await _settle(tester);
      expect(docs.saved?.stepIndex, 0);
      await tester.tap(next);
      await _settle(tester);
      expect(docs.saved?.stepIndex, 1);
      // Hinkulín reaguje na krok, ne jako by se teprve začínalo.
      for (final p in tester.widgetList<HinkulinPlayer>(
        find.byType(HinkulinPlayer),
      )) {
        expect(p.clip, isNot('excited'));
      }
      await _save(tester, name);
      expect(tester.takeException(), isNull);
      // Čas je zároveň tlačítko pauzy.
      await tester.tap(find.byTooltip('Pozastavit vaření'));
      await _settle(tester);
      expect(docs.saved?.status, SessionStatus.paused);
      expect(find.text('Pozastaveno'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('nákupní seznam: čitelné položky', (tester) async {
    final at = DateTime.utc(2026);
    ShoppingItem item(
      String name,
      String category, {
      double? q,
      String unit = '',
      bool done = false,
      String source = '',
    }) => ShoppingItem(
      id: name,
      listId: 'l1',
      name: name,
      quantity: q,
      unit: unit,
      checked: done,
      category: category,
      sources: [if (source.isNotEmpty) source],
      createdAt: at,
      updatedAt: at,
    );
    await _show(
      tester,
      recipes: [roast],
      list: ShoppingList(
        id: 'l1',
        name: 'Velký nákup',
        createdAt: at,
        updatedAt: at,
      ),
      items: [
        item(
          'Vepřová pečeně',
          ShoppingCategory.meat,
          q: 800,
          unit: 'g',
          source: 'Vepřová pečeně na česneku',
        ),
        item('Kuřecí prsa', ShoppingCategory.meat, q: 1, unit: 'kg'),
        item('Brambory', ShoppingCategory.vegetables, q: 2, unit: 'kg'),
        item(
          'Česnek',
          ShoppingCategory.vegetables,
          q: 1,
          unit: 'ks',
          done: true,
        ),
        item('Mléko', ShoppingCategory.dairy),
      ],
      child: const ShoppingScreen(listId: 'l1'),
    );
    await _save(tester, 'shopping_s24_ultra');
    expect(find.text('Brambory'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('chat: pamatuje si vaření a ukáže jídla z akcí', (tester) async {
    final now = DateTime.now();
    final book = _cookbook();
    final cooked = book.first.copyWith(
      lastCookedAt: now.subtract(const Duration(days: 1)),
    );
    await _show(
      tester,
      recipes: [cooked, ...book.skip(1)],
      offers: [
        _offer('tesco', 'Vepřová pečeně bez kosti', 99.9),
        _offer('tesco', 'Kuřecí prsní řízky', 129.9),
        _offer('jip', 'Mleté vepřové maso', 89.9),
      ],
      child: const Scaffold(
        backgroundColor: Colors.black,
        body: Align(
          alignment: Alignment.bottomCenter,
          child: Material(color: Color(0xFF1B1410), child: _ChatWhenReady()),
        ),
      ),
    );
    expect(find.textContaining('Včera bylo na stole:'), findsOneWidget);
    await tester.tap(find.text('Co je v akci?'));
    await _settle(tester);
    await _settle(tester);
    expect(find.textContaining('V akci:'), findsWidgets);
    expect(find.byKey(const Key('hinkulin-open-sales')), findsOneWidget);
    await _save(tester, 'hinkulin_chat_deals');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
