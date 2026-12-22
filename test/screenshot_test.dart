// Vykreslí domovskou obrazovku na rozměrech Samsung Galaxy S24 Ultra
// a iPhone 13 mini se skutečnými fonty a uloží PNG do build/screenshots
// (v CI se nahrají jako artefakt pro vizuální porovnání s předlohou).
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
import 'package:hinkredience/app/router.dart';
import 'package:hinkredience/core/app_theme.dart';
import 'package:hinkredience/core/material.dart';
import 'package:hinkredience/core/sale_dishes.dart';
import 'package:hinkredience/data/docs_repository.dart';
import 'package:hinkredience/data/kitchen_docs.dart';
import 'package:hinkredience/data/photo_store.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/data/recipe_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) return;
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File('${dir.path}/$f');
      if (file.existsSync()) {
        final bytes = file.readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
    }
    await loader.load();
  }

  // Stejné soubory, jaké jsou v aplikaci.
  final roboto = FontLoader('Roboto');
  for (final w in const ['Regular', 'Medium', 'Bold']) {
    final bytes = File('assets/fonts/Roboto-$w.ttf').readAsBytesSync();
    roboto.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await roboto.load();
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
  // Ručně psané akcenty z aplikace.
  final caveat = FontLoader('Caveat')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/Caveat-Bold.ttf').readAsBytesSync(),
        ),
      ),
    );
  await caveat.load();
  final editorial = FontLoader('NotoSerifHome')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/NotoSerifHome-Bold.ttf').readAsBytesSync(),
        ),
      ),
    );
  await editorial.load();
}

List<Recipe> _recipes() {
  var n = 0;
  final now = DateTime.utc(2026, 11, 17);
  final list = [
    for (final dish in allSaleDishes)
      dishToRecipe(dish, newId: () => 'id${n++}', now: now),
  ];
  // Pár oblíbených jako v předloze.
  const fav = {
    'Svíčková na smetaně',
    'Lasagne s masovým ragú',
    'Pečená kuřecí stehna s bramborami',
    'Bramboráky s kysaným zelím',
  };
  return [
    for (final r in list)
      fav.contains(r.title) ? r.copyWith(isFavorite: true) : r,
    Recipe(
      id: 'losos',
      title: 'Losos sous-vide 43 °C',
      category: 'Ryby',
      prepMinutes: 10,
      cookMinutes: 32,
      tags: const ['Sous-vide', 'Pánev', 'Rychlá večeře'],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      steps: const [
        RecipeStep(
          id: 's1',
          instruction: 'Připravujte ve vodní lázni při 43 °C po dobu 30 minut.',
          durationMinutes: 30,
        ),
        RecipeStep(
          id: 's2',
          instruction: 'Krátce opečte na rozpálené pánvi.',
          durationMinutes: 2,
        ),
      ],
    ),
  ];
}

Future<void> _shot(
  WidgetTester tester, {
  required String name,
  required Size logical,
  required double dpr,
  double scrollBy = 0,
  List<Finder> taps = const [],
  String location = Routes.home,
  List<Recipe>? recipes,
  List<MealPlanEntry> plan = const [],
}) async {
  tester.view.physicalSize = logical * dpr;
  tester.view.devicePixelRatio = dpr;
  tester.view.padding = FakeViewPadding(top: 40 * dpr, bottom: 24 * dpr);
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({'greeting_name': 'Pájo'});
  final prefs = await SharedPreferences.getInstance();
  final router = createRouter(initialLocation: location);
  addTearDown(router.dispose);
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appConfigProvider.overrideWithValue(AppConfig.load(prefs)),
          photoStoreProvider.overrideWithValue(
            PhotoStore(Directory.systemTemp),
          ),
          recipeRepositoryProvider.overrideWith(
            (ref) => Completer<RecipeRepository>().future,
          ),
          docsRepositoryProvider.overrideWith(
            (ref) => Completer<DocsRepository>().future,
          ),
          allRecipesProvider.overrideWith(
            (ref) => Stream.value(recipes ?? _recipes()),
          ),
          shoppingProvider.overrideWith((ref) => Stream.value(const [])),
          weekPlanProvider.overrideWith((ref, monday) => Stream.value(plan)),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          locale: const Locale('cs'),
          supportedLocales: const [Locale('cs')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  // Obrázky z assetů se dekódují mimo falešný čas testu.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      final image = element.widget as Image;
      await precacheImage(image.image, element);
    }
  });
  await tester.pumpAndSettle();
  for (final finder in taps) {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }
  if (scrollBy != 0) {
    await tester.drag(
      find.byKey(const Key('home-scroll')),
      Offset(0, -scrollBy),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final image = element.widget as Image;
        await precacheImage(image.image, element);
      }
    });
    await tester.pumpAndSettle();
  }
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  final out = File('build/screenshots/$name.png')..createSync(recursive: true);
  out.writeAsBytesSync(bytes!);
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('snímek: Galaxy S24 Ultra', (tester) async {
    await _shot(
      tester,
      name: 'home_s24_ultra',
      logical: const Size(412, 891),
      dpr: 2,
    );
    expect(find.text('Kategorie receptů'), findsOneWidget);
  });

  testWidgets('snímek: nová kuchařka a doporučený recept', (tester) async {
    await _shot(
      tester,
      name: 'home_editorial_s24',
      logical: const Size(412, 891),
      dpr: 2,
      recipes: [
        Recipe(
          id: 'kure',
          title: 'Kuře s bramborami',
          category: 'Drůbež',
          prepMinutes: 15,
          cookMinutes: 55,
          createdAt: DateTime.utc(2026, 12, 9),
          updatedAt: DateTime.utc(2026, 12, 9),
          steps: const [
            RecipeStep(
              id: 's1',
              instruction: 'Kuře osolte a pečte s bramborami.',
            ),
          ],
        ),
      ],
    );
    expect(find.text('Vaříme spolu'), findsOneWidget);
    expect(find.text('Kuře s bramborami'), findsOneWidget);
  });

  testWidgets('snímek: Galaxy S24 Ultra – níž', (tester) async {
    await _shot(
      tester,
      name: 'home_s24_ultra_scrolled',
      logical: const Size(412, 891),
      dpr: 2,
      scrollBy: 700,
    );
  });

  testWidgets('snímek: iPhone 13 mini', (tester) async {
    await _shot(
      tester,
      name: 'home_iphone13mini',
      logical: const Size(375, 812),
      dpr: 2,
    );
    expect(find.text('Více'), findsOneWidget);
  });

  testWidgets('snímek: filtry Sous-vide + Do 60 min (S24 Ultra)', (
    tester,
  ) async {
    await _shot(
      tester,
      name: 'filters_s24_ultra',
      logical: const Size(412, 891),
      dpr: 2,
      taps: [
        find.byKey(const Key('filter-open-prep')),
        find.text('Sous-vide'),
        find.byKey(const Key('filter-done')),
        find.byKey(const Key('filter-open-time')),
        find.byKey(const Key('time-upTo60')),
        find.byKey(const Key('filter-done')),
      ],
      scrollBy: 260,
    );
    expect(find.text('Nalezeno: 1 recept'), findsOneWidget);
  });

  testWidgets('snímek: výběr času ve spodním panelu (S24 Ultra)', (
    tester,
  ) async {
    await _shot(
      tester,
      name: 'filter_sheet_s24_ultra',
      logical: const Size(412, 891),
      dpr: 2,
      taps: [find.byKey(const Key('filter-open-time'))],
    );
    expect(find.text('Podle času'), findsOneWidget);
  });

  testWidgets('snímek: prázdný výsledek s vysvětlením (iPhone 13 mini)', (
    tester,
  ) async {
    await _shot(
      tester,
      name: 'filters_empty_iphone13mini',
      logical: const Size(375, 812),
      dpr: 2,
      taps: [
        find.byKey(const Key('filter-open-prep')),
        find.text('Sous-vide'),
        find.byKey(const Key('filter-done')),
        find.byKey(const Key('filter-open-time')),
        find.byKey(const Key('time-upTo15')),
        find.byKey(const Key('filter-done')),
      ],
      scrollBy: 300,
    );
    expect(find.text('Nalezeno: 0 receptů'), findsOneWidget);
  });

  testWidgets('snímek: přehled receptů (S24 Ultra)', (tester) async {
    await _shot(
      tester,
      name: 'recipes_s24_ultra',
      logical: const Size(412, 891),
      dpr: 2,
      location: Routes.recipes,
      taps: [find.text('Hovězí maso').first],
    );
  });

  testWidgets('snímek: detail receptu (S24 Ultra)', (tester) async {
    await _shot(
      tester,
      name: 'detail_s24_ultra',
      logical: const Size(412, 891),
      dpr: 2,
      location: Routes.recipe('id0'),
    );
    expect(find.byKey(const Key('start-cooking')), findsOneWidget);
  });

  testWidgets('snímek: detail receptu – postup (iPhone 13 mini)', (
    tester,
  ) async {
    await _shot(
      tester,
      name: 'detail_steps_iphone13mini',
      logical: const Size(375, 812),
      dpr: 2,
      location: Routes.recipe('id0'),
      taps: [find.text('Postup')],
    );
  });

  testWidgets('snímek: plán vaření s fotkami (S24 Ultra)', (tester) async {
    final now = DateTime.now();
    final recipes = _recipes();
    MealPlanEntry meal(String id, String type, Recipe? recipe, String title) =>
        MealPlanEntry(
          id: id,
          day: dayKey(now),
          mealType: type,
          recipeId: recipe?.id,
          title: recipe?.title ?? title,
          updatedAt: now,
        );
    await _shot(
      tester,
      name: 'plan_s24_ultra',
      logical: const Size(412, 891),
      dpr: 2,
      location: Routes.plan,
      recipes: recipes,
      plan: [
        meal('m1', MealType.lunch, recipes.first, ''),
        meal('m2', MealType.dinner, null, '${recipes.first.title} (zbytek)'),
      ],
    );
    expect(find.text('Dnes'), findsOneWidget);
    expect(find.text(recipes.first.title), findsOneWidget);
    // Každý den nabízí snídani, oběd i večeři.
    expect(find.byType(ActionChip), findsAtLeastNWidgets(6));
    expect(find.text('Další…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('snímek: přihlášení (S24 Ultra)', (tester) async {
    await _shot(
      tester,
      name: 'auth_s24_ultra',
      logical: const Size(412, 891),
      dpr: 2,
      location: Routes.auth,
    );
  });

  // (Nákupní seznam a editor v tomto testu jen čekají na databázi.)
  for (final (name, location) in [
    ('more', Routes.more),
    ('kitchen', Routes.kitchen),
  ]) {
    testWidgets('snímek: $name (S24 Ultra)', (tester) async {
      await _shot(
        tester,
        name: '${name}_s24_ultra',
        logical: const Size(412, 891),
        dpr: 2,
        location: location,
      );
    });
  }
}
