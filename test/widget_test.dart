import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hinkredience/app/app_config.dart';
import 'package:hinkredience/app/kitchen_providers.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/app/router.dart';
import 'package:hinkredience/core/app_theme.dart';
import 'package:hinkredience/core/material.dart';
import 'package:hinkredience/core/screen_wake.dart';
import 'package:hinkredience/core/recipe_link_notes.dart';
import 'package:hinkredience/core/shopping_photo.dart';
import 'package:hinkredience/data/docs_repository.dart';
import 'package:hinkredience/data/kitchen_docs.dart';
import 'package:hinkredience/data/photo_store.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/data/recipe_repository.dart';
import 'package:hinkredience/features/cooking/cooking_screen.dart';
import 'package:hinkredience/features/kitchen/wishes.dart';
import 'package:hinkredience/features/photos/photo_editor.dart';
import 'package:hinkredience/features/more/timer_screen.dart';
import 'package:hinkredience/features/recipes/recipe_detail_screen.dart';
import 'package:hinkredience/features/recipes/tags_screen.dart';
import 'package:hinkredience/features/shell/main_shell.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

/// Sestaví aplikaci nad pevným seznamem receptů (bez databáze a sítě).
/// Zaznamenává zapínání a vypínání nevypínání displeje.
class FakeScreenWake implements ScreenWake {
  final calls = <bool>[];

  bool? get last => calls.isEmpty ? null : calls.last;

  @override
  Future<void> keepOn(bool on) async => calls.add(on);
}

var screenWake = FakeScreenWake();

/// Klepne na tlačítko ve vodorovné řadě filtrů: řadu posune na začátek
/// a pak po kouscích, dokud tlačítko není vidět (jako prstem).
/// Otevře skupinu filtrů [row], klepne na volbu a panel zavře.
Future<void> tapPill(WidgetTester tester, Finder finder, String row) async {
  final open = find.byKey(Key(row));
  await tester.ensureVisible(open);
  await tester.pumpAndSettle();
  await tester.tap(open);
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('filter-done')));
  await tester.pumpAndSettle();
}

const prepRow = 'filter-open-prep';
const timeRow = 'filter-open-time';
const occasionRow = 'filter-open-occasion';

Future<GoRouter> pumpApp(
  WidgetTester tester, {
  required String location,
  List<Recipe> recipes = const [],
  Map<String, Object> preferences = const {},
  List<ShoppingList> shoppingLists = const [],
  List<ShoppingItem> shoppingItems = const [],
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(preferences);
  final prefs = await SharedPreferences.getInstance();
  final router = createRouter(initialLocation: location);
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appConfigProvider.overrideWithValue(AppConfig.load(prefs)),
        photoStoreProvider.overrideWithValue(PhotoStore(Directory.systemTemp)),
        // Databáze se v těchto testech nepoužívá – čeká se na ni „věčně“.
        recipeRepositoryProvider.overrideWith(
          (ref) => Completer<RecipeRepository>().future,
        ),
        docsRepositoryProvider.overrideWith(
          (ref) => Completer<DocsRepository>().future,
        ),
        allRecipesProvider.overrideWith((ref) => Stream.value(recipes)),
        shoppingListsProvider.overrideWith(
          (ref) => Stream.value([
            for (final list in shoppingLists)
              ShoppingListSummary(
                list: list,
                remaining: shoppingItems
                    .where((i) => i.listId == list.id && !i.checked)
                    .length,
                total: shoppingItems.where((i) => i.listId == list.id).length,
              ),
          ]),
        ),
        shoppingListProvider.overrideWith(
          (ref, id) =>
              Stream.value(shoppingLists.where((l) => l.id == id).firstOrNull),
        ),
        shoppingItemsProvider.overrideWith(
          (ref, id) => Stream.value([
            for (final i in shoppingItems)
              if (i.listId == id) i,
          ]),
        ),
        shoppingProvider.overrideWith((ref) => Stream.value(shoppingItems)),
        screenWakeProvider.overrideWithValue(screenWake),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.dark(),
        locale: const Locale('cs'),
        supportedLocales: const [Locale('cs')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  setUp(() => screenWake = FakeScreenWake());

  testWidgets('hlavní obrazovka zdraví a nabízí první recept', (tester) async {
    await pumpApp(tester, location: Routes.home);

    // Bez zadané přezdívky jen „Ahoj“ (host nemá vidět cizí jméno).
    expect(find.text('Ahoj'), findsOneWidget);
    expect(find.textContaining('Pájo'), findsNothing);
    expect(find.text('Co dnes vaříme?'), findsOneWidget);
    expect(find.text('Hledat recept, surovinu nebo štítek…'), findsOneWidget);
    expect(find.text('HINKredience°'), findsOneWidget);
    expect(find.text('Moje kuchařka'), findsOneWidget);
    expect(find.text('Kategorie receptů'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Přidej první recept'),
      find.byKey(const Key('home-scroll')),
      const Offset(0, -200),
    );
    expect(find.text('Přidej první recept'), findsOneWidget);
    for (final label in ['Domů', 'Recepty', 'Nákup', 'Plán', 'Více']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('oslovení se bere z nastavení', (tester) async {
    await pumpApp(
      tester,
      location: Routes.home,
      preferences: {'greeting_name': 'Martinko'},
    );
    expect(find.text('Ahoj Martinko'), findsOneWidget);
  });

  testWidgets('kategorie na hlavní obrazovce mají skutečné počty receptů', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.home,
      recipes: [
        sampleRecipe(),
        sampleRecipe(id: 'r2', title: 'Svíčková'),
        sampleRecipe(
          id: 'r3',
          title: 'Bramborová polévka',
          category: 'Polévky',
        ).copyWith(isFavorite: true),
      ],
    );
    await tester.dragUntilVisible(
      find.text('Všechny kategorie'),
      find.byKey(const Key('home-scroll')),
      const Offset(0, -160),
    );
    await tester.pumpAndSettle();
    expect(find.text('Vepřové maso'), findsOneWidget);
    expect(find.text('Hovězí maso'), findsOneWidget);
    expect(find.text('Polévky'), findsOneWidget);
    expect(find.text('1 recept'), findsNWidgets(3));
    expect(find.text('Dipy'), findsOneWidget);
    expect(find.text('Marinády'), findsOneWidget);
    expect(find.text('0 receptů'), findsNWidgets(13));

    await tester.dragUntilVisible(
      find.text('Oblíbené recepty'),
      find.byKey(const Key('home-scroll')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bramborová polévka'), findsWidgets);

    await tester.dragUntilVisible(
      find.text('Doporučujeme dnes'),
      find.byKey(const Key('home-scroll')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Doporučujeme dnes'), findsOneWidget);
    expect(find.text('Přidej první recept'), findsNothing);
  });

  testWidgets('složky spotřebičů ukazují jen vhodné recepty', (tester) async {
    await pumpApp(
      tester,
      location: Routes.recipes,
      recipes: [
        sampleRecipe(
          id: 'friteza-1',
          title: 'Křupavé stripsy',
          category: 'Drůbež',
        ).copyWith(equipment: const ['Horkovzdušná fritéza']),
        sampleRecipe(
          id: 'hrnec-1',
          title: 'Silný vývar',
          category: 'Polévky',
        ).copyWith(equipment: const ['Tesla EliteCook K70']),
      ],
    );
    expect(find.text('Podle spotřebiče'), findsOneWidget);
    expect(
      find.byKey(const Key('appliance-folder-elitecook-k70')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('appliance-folder-airfryer')));
    await tester.pumpAndSettle();
    expect(find.text('Křupavé stripsy'), findsOneWidget);
    expect(find.text('Silný vývar'), findsNothing);
    expect(find.text('Horkovzdušná fritéza'), findsOneWidget);
  });

  testWidgets('metody otevřou správné přehledy a prázdná složka zůstane', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.recipes,
      recipes: [
        sampleRecipe(
          id: 'slow-1',
          title: 'Trhané vepřové',
        ).copyWith(tags: ['Pomalé vaření']),
      ],
    );
    final slow = find.byKey(const Key('appliance-folder-slow-cook'));
    expect(slow, findsOneWidget);
    expect(find.byKey(const Key('appliance-folder-airfryer')), findsOneWidget);
    await tester.tap(slow);
    await tester.pumpAndSettle();
    expect(find.text('Trhané vepřové'), findsOneWidget);
    await tester.tap(find.text('Kategorie'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appliance-folder-pressure-cook')));
    await tester.pumpAndSettle();
    expect(find.text('Tady zatím nic není'), findsOneWidget);
    expect(find.text('Trhané vepřové'), findsNothing);
  });

  testWidgets('Marinády nabízejí Hodí se k ve složce i detailu', (
    tester,
  ) async {
    final marinade = sampleRecipe(
      id: 'rub',
      title: 'Memphis Dust',
      category: 'Marinády',
    ).copyWith(tags: ['Maso: Vepřové', 'Úprava: Pomalé pečení']);
    await pumpApp(
      tester,
      location: Routes.recipesWith(group: 'marinady'),
      recipes: [marinade],
    );
    await tester.tap(find.byKey(const Key('marinade-folder-picker')));
    await tester.pumpAndSettle();
    final result = find.byKey(const ValueKey('marinade-match-rub'));
    await tester.ensureVisible(result);
    await tester.tap(result);
    await tester.pumpAndSettle();
    final details = find.byKey(const Key('recipe-pairings'));
    await tester.ensureVisible(details);
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.text('Maso: Vepřové'), findsWidgets);
    expect(find.text('Úprava: Pomalé pečení'), findsWidgets);
  });

  testWidgets('Marináda na řízky otevře konkrétní uložený recept', (
    tester,
  ) async {
    final dish = sampleRecipe(
      id: 'rizky',
      title: 'Kuřecí řízky s bramborovým salátem',
      category: 'Drůbež a králík',
    );
    final marinade = sampleRecipe(
      id: 'smetana',
      title: 'Smetanová marináda na řízky',
      category: 'Marinády',
    );
    await pumpApp(
      tester,
      location: Routes.recipe(dish.id),
      recipes: [dish, marinade],
    );
    final button = find.byKey(const Key('recipe-marinade'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text(marinade.title), findsOneWidget);
    expect(button, findsNothing);
    await tester.tap(find.byTooltip('Zpět'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<RecipeDetailScreen>(find.byType(RecipeDetailScreen))
          .recipeId,
      dish.id,
    );
    expect(button, findsOneWidget);
  });

  testWidgets('Navazující recept otevře konkrétní recept a umožní návrat', (
    tester,
  ) async {
    const targetId = '11111111-1111-4111-8111-111111111111';
    const deletedId = '22222222-2222-4222-8222-222222222222';
    const selfId = '33333333-3333-4333-8333-333333333333';
    final main =
        sampleRecipe(
          id: selfId,
          title: 'Pečené kuře s glazurou',
          category: 'Drůbež',
        ).copyWith(
          notes: withRecipeLinkNotes('Čistá poznámka', [
            targetId,
            deletedId,
            selfId,
          ]),
        );
    final marinade = sampleRecipe(
      id: targetId,
      title: 'Máslovo-česneková injekční marináda',
      category: 'Marinády',
    );
    final deleted = sampleRecipe(id: deletedId)
        .copyWith(deletedAt: DateTime.utc(2026));
    await pumpApp(
      tester,
      location: Routes.recipe(main.id),
      recipes: [main, marinade, deleted],
    );
    final button = find.byKey(const ValueKey('recipe-linked-$targetId'));
    expect(
      find.byKey(const ValueKey('recipe-linked-$deletedId')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('recipe-linked-$selfId')), findsNothing);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text(marinade.title), findsOneWidget);
    await tester.tap(find.byTooltip('Zpět'));
    await tester.pumpAndSettle();
    expect(button, findsOneWidget);
  });

  testWidgets('Hodí se k tomu otevře uložený dip a odliší neuložený tip', (
    tester,
  ) async {
    final main = sampleRecipe(
      id: 'nuggets',
      title: 'Kuřecí nugetky',
      category: 'Drůbež',
    );
    final dip = sampleRecipe(
      id: 'belgicka',
      title: 'Belgická omáčka',
      category: 'Dipy',
    );
    await pumpApp(
      tester,
      location: Routes.recipe(main.id),
      recipes: [main, dip],
    );
    final button = find.byKey(const Key('recipe-pairings'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Přílohy'), findsOneWidget);
    expect(find.text('Dipy a omáčky'), findsOneWidget);
    final fries = tester.widget<ListTile>(
      find.byKey(const Key('recipe-pairing-Domácí hranolky')),
    );
    expect(fries.onTap, isNull);
    expect(find.textContaining('není uložený v kuchařce'), findsWidgets);
    final saved = find.byKey(const Key('recipe-pairing-belgicka'));
    await tester.ensureVisible(saved);
    await tester.pumpAndSettle();
    await tester.tap(saved);
    await tester.pumpAndSettle();
    expect(find.text('Dipy a omáčky'), findsNothing);
    expect(find.text(dip.title), findsOneWidget);
    await tester.tap(find.byTooltip('Zpět'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<RecipeDetailScreen>(find.byType(RecipeDetailScreen))
          .recipeId,
      main.id,
    );
  });

  testWidgets('nový vzhled: tlačítko otevře Vaříme spolu a navigace zůstane', (
    tester,
  ) async {
    final recipe = sampleRecipe().copyWith(
      lastCookedAt: DateTime.utc(2026, 12, 9),
    );
    final router = await pumpApp(
      tester,
      location: Routes.home,
      recipes: [recipe],
    );
    expect(find.text('Plán'), findsOneWidget);
    for (final section in ['prep', 'time', 'occasion']) {
      expect(find.byKey(Key('filter-open-$section')), findsOneWidget);
    }
    await tester.tap(find.byKey(const Key('home-dish-action')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      tester.widget<CookingScreen>(find.byType(CookingScreen)).recipeId,
      recipe.id,
    );
    router.pop();
    await tester.pumpAndSettle();
    final onHome = find.byKey(const Key('home-scroll'));
    final lastCooked = find.byKey(const Key('home-last-cooked'));
    await tester.dragUntilVisible(lastCooked, onHome, const Offset(0, -160));
    await tester.tap(lastCooked);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<RecipeDetailScreen>(find.byType(RecipeDetailScreen))
          .recipeId,
      recipe.id,
    );
  });

  testWidgets('nová dlaždice Lahůdky používá skutečný filtr', (tester) async {
    await pumpApp(
      tester,
      location: Routes.home,
      recipes: [
        sampleRecipe(),
        sampleRecipe(
          id: 'deli',
          title: 'Pochoutkový salát',
          category: 'Lahůdky',
        ),
      ],
    );
    final tile = find.byKey(const Key('home-highlight-deli'));
    await tester.dragUntilVisible(
      tile,
      find.byKey(const Key('home-scroll')),
      const Offset(0, -150),
    );
    await Scrollable.ensureVisible(tester.element(tile), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Nalezeno: 1 recept'), findsOneWidget);
    expect(find.text('Pochoutkový salát'), findsOneWidget);
    expect(find.text('Žebra BBQ'), findsNothing);
  });

  testWidgets('hledání a filtry na hlavní obrazovce se kombinují', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.home,
      recipes: [
        sampleRecipe(),
        sampleRecipe(id: 'r2', title: 'Svíčková na smetaně'),
        Recipe(
          id: 'r3',
          title: 'Rychlá omeleta',
          category: 'Bezmasá jídla',
          prepMinutes: 5,
          cookMinutes: 10,
          tags: const ['Rychlá večeře'],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          ingredients: const [Ingredient(id: 'i', name: 'Vejce')],
          steps: const [
            RecipeStep(id: 's', instruction: 'Na pánvi usmažte vejce.'),
          ],
        ),
      ],
    );
    await tester.enterText(find.byType(TextField), 'smetan');
    await tester.pumpAndSettle();
    expect(find.text('Nalezeno: 1 recept'), findsOneWidget);
    expect(find.text('Svíčková na smetaně'), findsOneWidget);

    await tester.tap(find.byTooltip('Vymazat hledání'));
    await tester.pumpAndSettle();
    await tapPill(tester, find.text('Pánev'), prepRow);
    expect(find.text('Nalezeno: 1 recept'), findsOneWidget);
    expect(find.text('Rychlá omeleta'), findsOneWidget);

    // Kombinace: pánev + trouba = recept musí používat obojí. Žádný z
    // ukázkových receptů to nemá – omeleta je jen na pánvi.
    await tapPill(tester, find.text('Trouba'), prepRow);
    expect(find.text('Nalezeno: 0 receptů'), findsOneWidget);

    // Jednotlivý filtr jde odebrat jedním klepnutím: zůstane jen Trouba.
    await tester.ensureVisible(find.byKey(const Key('remove-filter-Pánev')));
    await tester.tap(find.byKey(const Key('remove-filter-Pánev')));
    await tester.pumpAndSettle();
    expect(find.text('Nalezeno: 2 recepty'), findsOneWidget);
    expect(find.text('Rychlá omeleta'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('clear-all-filters')));
    await tester.tap(find.byKey(const Key('clear-all-filters')));
    await tester.pumpAndSettle();
    expect(find.text('Kategorie receptů'), findsOneWidget);
  });

  testWidgets(
    'Sous-vide + Do 60 minut najde lososa; prázdný výsledek vysvětlí',
    (tester) async {
      final losos = Recipe(
        id: 'losos',
        title: 'Losos sous-vide 43 °C',
        category: 'Ryby',
        prepMinutes: 10,
        cookMinutes: 32,
        tags: const ['Sous-vide', 'Pánev'],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        ingredients: const [Ingredient(id: 'i', name: 'Losos')],
        steps: const [
          RecipeStep(
            id: 's1',
            instruction:
                'Připravujte ve vodní lázni při 43 °C po dobu 30 minut.',
            durationMinutes: 30,
          ),
          RecipeStep(
            id: 's2',
            instruction: 'Krátce opečte na rozpálené pánvi.',
            durationMinutes: 2,
          ),
        ],
      );
      await pumpApp(
        tester,
        location: Routes.home,
        recipes: [losos, sampleRecipe()],
      );
      await tapPill(tester, find.text('Sous-vide'), prepRow);
      await tapPill(tester, find.byKey(const Key('time-upTo60')), timeRow);
      expect(find.text('Nalezeno: 1 recept'), findsOneWidget);
      expect(find.text('Losos sous-vide 43 °C'), findsOneWidget);
      expect(find.text('Ryby · 42 min'), findsOneWidget);

      // Do 15 minut už losos nesplní – aplikace řekne proč.
      await tapPill(tester, find.byKey(const Key('time-upTo60')), timeRow);
      await tapPill(tester, find.byKey(const Key('time-upTo15')), timeRow);
      expect(find.text('Nalezeno: 0 receptů'), findsOneWidget);
      await tester.ensureVisible(find.text('Téměř vyhovují'));
      expect(find.text('Nevyhovuje: celkový čas 42 min'), findsOneWidget);

      // Aktivní práce lososa je 10 minut → vyhoví.
      await tapPill(tester, find.byKey(const Key('time-mode-active')), timeRow);
      expect(find.text('Nalezeno: 1 recept'), findsOneWidget);
      expect(find.text('Ryby · aktivně 10 min'), findsOneWidget);
    },
  );

  testWidgets('kategorie na hlavní obrazovce se kombinuje s příležitostí', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.home,
      recipes: [
        sampleRecipe(),
        Recipe(
          id: 'k',
          title: 'Kuřecí karbanátky',
          category: 'Drůbež a králík',
          prepMinutes: 25,
          cookMinutes: 30,
          tags: const ['Pro děti'],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
        Recipe(
          id: 'c',
          title: 'Kuřecí kari',
          category: 'Drůbež a králík',
          prepMinutes: 15,
          cookMinutes: 25,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      ],
    );
    final home = find.byKey(const Key('home-scroll'));
    await tester.dragUntilVisible(
      find.text('Drůbež a králík'),
      home,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drůbež a králík'));
    await tester.pumpAndSettle();
    expect(find.text('Nalezeno: 2 recepty'), findsOneWidget);
    await tester.drag(home, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tapPill(tester, find.text('Pro děti'), occasionRow);
    await tapPill(tester, find.byKey(const Key('time-upTo60')), timeRow);
    expect(find.text('Nalezeno: 1 recept'), findsOneWidget);
    expect(find.text('Kuřecí karbanátky'), findsOneWidget);
    expect(find.text('Kuřecí kari'), findsNothing);
  });

  testWidgets('recept bez času ukazuje „Čas neuveden“', (tester) async {
    await pumpApp(
      tester,
      location: Routes.home,
      recipes: [
        Recipe(
          id: 'x',
          title: 'Salát bez času',
          category: 'Přílohy',
          tags: const ['Rychlá večeře'],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      ],
    );
    // Starší štítek „Rychlá večeře“ patří do filtru Rychlé jídlo.
    await tapPill(tester, find.text('Rychlé jídlo'), occasionRow);
    expect(find.text('Přílohy · Čas neuveden'), findsOneWidget);
  });

  testWidgets('plán, nákup a deník jsou funkční, AI je poctivě vypnutá', (
    tester,
  ) async {
    await pumpApp(tester, location: Routes.home);
    expect(find.text('Brzy'), findsNothing);
    await tester.dragUntilVisible(
      find.text('Další funkce'),
      find.byKey(const Key('home-scroll')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    // AI je placená a ve výchozím stavu vypnutá (import funguje i bez ní).
    expect(find.text('Vypnuto'), findsNWidgets(2));

    await tester.tap(find.text('Plán'));
    await tester.pumpAndSettle();
    expect(find.text('Snídaně'), findsWidgets);
    expect(find.byTooltip('Nakoupit na tento týden'), findsOneWidget);
  });

  testWidgets('záložka Štítky ukazuje příležitosti a způsoby přípravy', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.tags,
      recipes: [
        sampleRecipe().copyWith(tags: const ['Pro děti', 'Grilovačka']),
      ],
    );
    expect(find.text('Pro děti · 1'), findsOneWidget);
    expect(find.text('Trouba · 1'), findsOneWidget);
    expect(find.text('Grilovačka · 1'), findsOneWidget);
    // Štítky se vybírají a kombinují, recepty ukáže tlačítko dole.
    await tester.ensureVisible(find.text('Pro děti · 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pro děti · 1'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Grilovačka · 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grilovačka · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Zobrazit 1 recept'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tags-show')));
    await tester.pumpAndSettle();
    expect(find.text('Žebra BBQ'), findsOneWidget);
  });

  testWidgets('seznam receptů: kategorie, hledání bez diakritiky', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.recipes,
      recipes: [
        sampleRecipe(),
        sampleRecipe(
          id: 'r2',
          title: 'Svíčková na smetaně',
          category: 'Omáčky',
        ),
      ],
    );

    // Výchozí pohled: fotografické karty 11 skupin.
    expect(find.text('Vepřové maso'), findsOneWidget);
    expect(find.text('Pečivo a těsta'), findsOneWidget);
    expect(find.text('Žebra BBQ'), findsNothing);

    await tester.enterText(find.byType(TextField), 'svickova');
    await tester.pumpAndSettle();
    expect(find.text('Svíčková na smetaně'), findsOneWidget);
    expect(find.text('Žebra BBQ'), findsNothing);

    await tester.enterText(find.byType(TextField), 'losos');
    await tester.pumpAndSettle();
    expect(find.text('Nic jsme nenašli'), findsOneWidget);
  });

  testWidgets('klepnutí na kategorii vyfiltruje recepty', (tester) async {
    await pumpApp(
      tester,
      location: Routes.recipes,
      recipes: [
        sampleRecipe(),
        sampleRecipe(
          id: 'r2',
          title: 'Svíčková na smetaně',
          category: 'Omáčky',
        ),
      ],
    );
    await tester.ensureVisible(find.text('Vepřové maso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vepřové maso'));
    await tester.pumpAndSettle();
    expect(find.text('Žebra BBQ'), findsOneWidget);
    expect(find.text('Svíčková na smetaně'), findsNothing);
  });

  testWidgets('Zpět vrací o krok: skupina → přehled → Domů', (tester) async {
    final router = await pumpApp(
      tester,
      location: Routes.recipes,
      recipes: [
        sampleRecipe(),
        sampleRecipe(
          id: 'r2',
          title: 'Svíčková na smetaně',
          category: 'Omáčky',
        ),
      ],
    );
    await tester.ensureVisible(find.text('Vepřové maso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vepřové maso'));
    await tester.pumpAndSettle();
    expect(find.text('Žebra BBQ'), findsOneWidget);

    // 1. Zpět: zpátky na přehled skupin (aplikace se nezavře).
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Pečivo a těsta'), findsOneWidget);
    expect(find.text('Žebra BBQ'), findsNothing);

    // Hledání: Zpět ho nejdřív zruší.
    await tester.enterText(find.byType(TextField), 'svickova');
    await tester.pumpAndSettle();
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Pečivo a těsta'), findsOneWidget);

    // 2. Zpět: z jiné záložky na Domů.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, Routes.home);

    // 3. Zpět na Domů: odchod je možný jen po potvrzení.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Ukončit HINKredience?'), findsOneWidget);
    await tester.tap(find.text('Zůstat'));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, Routes.home);
  });

  testWidgets('Domů: Zpět zruší vybranou kategorii, odchod potvrdí', (
    tester,
  ) async {
    await pumpApp(tester, location: Routes.home, recipes: [sampleRecipe()]);
    final pork = find.text('Vepřové maso');
    final scroll = find.byKey(const Key('home-scroll'));
    for (var i = 0; i < 12 && pork.hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(scroll, const Offset(0, -130));
      await tester.pumpAndSettle();
    }
    expect(pork.hitTestable(), findsOneWidget);
    await tester.tap(pork.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Aktivní filtry: 1'), findsOneWidget);
    // Kořen musí blokovat i prediktivní gesto Androidu (nikoli jen
    // simulované handlePopRoute, které může obsloužit vnořená trasa).
    final shellRoute = ModalRoute.of(tester.element(find.byType(MainShell)));
    expect(shellRoute?.popDisposition, RoutePopDisposition.doNotPop);

    expect(await shellRoute!.navigator!.maybePop(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Aktivní filtry: 1'), findsNothing);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Ukončit HINKredience?'), findsOneWidget);
    await tester.tap(find.text('Zůstat'));
    await tester.pumpAndSettle();
    expect(find.text('HINKredience°'), findsOneWidget);
  });

  testWidgets('Zpět vrací na předchozí záložku', (tester) async {
    final router = await pumpApp(tester, location: Routes.home);
    await tester.tap(find.text('Recepty').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plán').last);
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, Routes.plan);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, Routes.recipes);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, Routes.home);
  });

  testWidgets('záložka Oblíbené ukazuje jen oblíbené', (tester) async {
    await pumpApp(
      tester,
      location: Routes.favorites,
      recipes: [
        sampleRecipe(),
        sampleRecipe(id: 'r2', title: 'Svíčková').copyWith(isFavorite: true),
      ],
    );
    expect(find.text('Svíčková'), findsOneWidget);
    expect(find.text('Žebra BBQ'), findsNothing);
  });

  testWidgets('detail receptu přepočítává porce', (tester) async {
    await pumpApp(
      tester,
      location: Routes.recipe('recipe-1'),
      recipes: [sampleRecipe()],
    );

    expect(find.text('Žebra BBQ'), findsOneWidget);
    // Recept na 4 porce se otevře přepočtený na výchozích 6 porcí.
    expect(find.text('Suroviny (6 porcí)'), findsOneWidget);
    expect(find.text('3 kg'), findsOneWidget);
    expect(find.text('300 ml'), findsOneWidget);

    await tester.tap(find.byTooltip('Více porcí'));
    await tester.pump();
    await tester.tap(find.byTooltip('Více porcí'));
    await tester.pumpAndSettle();
    expect(find.text('Suroviny (8 porcí)'), findsOneWidget);
    expect(find.text('4 kg'), findsOneWidget);
    expect(find.text('400 ml'), findsOneWidget);

    await tester.tap(find.text('Postup'));
    await tester.pumpAndSettle();
    expect(find.text('Přikryjte alobalem a pečte.'), findsOneWidget);
    expect(find.text('150 °C'), findsOneWidget);
    expect(find.text('3 h'), findsOneWidget);
  });

  testWidgets('marináda začíná jednou dávkou a přepočítá přesnou váhu masa', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.recipe('recipe-1'),
      recipes: [
        sampleRecipe(category: 'Marinády').copyWith(
          title: 'Injekční marináda',
          servings: 1,
          description: 'Na 1 celé kuře.',
          altYield: 1.6,
          altYieldUnit: 'kg',
          ingredients: const [
            Ingredient(id: 'i1', name: 'Vývar', quantity: 100, unit: 'ml'),
            Ingredient(id: 'i2', name: 'Máslo', quantity: 25, unit: 'g'),
          ],
        ),
      ],
    );
    final button = find.byKey(const ValueKey('marinade-amount'));
    await tester.ensureVisible(button);
    expect(find.text('6 porcí'), findsNothing);
    expect(find.text('100 ml'), findsOneWidget);
    expect(find.text('480 ml'), findsNothing);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('marinade-amount-input')),
      '3,2',
    );
    await tester.pump();
    await tester.tap(find.text('Přepočítat'));
    await tester.pumpAndSettle();
    expect(find.text('3,2 kg masa'), findsWidgets);
    expect(find.text('200 ml'), findsOneWidget);
    expect(find.text('50 g'), findsOneWidget);
  });

  testWidgets('detail ukáže plech, seskupí suroviny a drží tlačítko dole', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.recipe('recipe-1'),
      recipes: [
        sampleRecipe().copyWith(
          title: 'Zkušební řezy',
          servings: 24,
          yieldUnit: 'ks',
          equipment: const ['Plech 42 × 32 cm', 'Trouba'],
          ingredients: const [
            Ingredient(
              id: 'i1',
              name: 'Vejce',
              quantity: 6,
              unit: 'ks',
              note: 'Korpus',
            ),
            Ingredient(
              id: 'i2',
              name: 'Mouka',
              quantity: 130,
              unit: 'g',
              note: 'Korpus',
            ),
            Ingredient(
              id: 'i3',
              name: 'Tvaroh',
              quantity: 750,
              unit: 'g',
              note: 'Krém; pokojová teplota.',
            ),
          ],
        ),
      ],
    );
    expect(find.text('Plech 42 × 32 cm').hitTestable(), findsOneWidget);
    expect(find.text('24 ks').hitTestable(), findsOneWidget);
    expect(find.text('Korpus'), findsOneWidget);
    expect(find.text('Krém'), findsOneWidget);
    expect(find.text('pokojová teplota.'), findsOneWidget);
    final cook = find.byKey(const Key('start-cooking'));
    final y = tester.getCenter(cook).dy;
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -320),
    );
    await tester.pumpAndSettle();
    expect(cook.hitTestable(), findsOneWidget);
    expect(tester.getCenter(cook).dy, y);
    await tester.tap(cook);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(CookingScreen), findsOneWidget);
  });

  testWidgets('detail přepíná varianty výnosu: 4 porce ↔ 1 l', (tester) async {
    await pumpApp(
      tester,
      location: Routes.recipe('recipe-1'),
      recipes: [sampleRecipe().copyWith(altYield: 1.0, altYieldUnit: 'l')],
      // Přepínání variant výnosu, ne výchozí počet porcí.
      preferences: {'servings.default': 4},
    );
    expect(find.text('Suroviny (4 porce)'), findsOneWidget);
    expect(find.text('1 l'), findsOneWidget);

    await tester.tap(find.text('1 l'));
    await tester.pumpAndSettle();
    expect(find.text('Suroviny (1 l)'), findsOneWidget);
    expect(find.text('2 kg'), findsOneWidget);

    await tester.tap(find.byTooltip('Více litrů'));
    await tester.pumpAndSettle();
    expect(find.text('Suroviny (1,25 l)'), findsOneWidget);
    expect(find.text('2,5 kg'), findsOneWidget);
    expect(find.text('250 ml'), findsOneWidget);

    // Zpět na porce: stejné množství = 5 porcí.
    await tester.tap(find.text('4 porce').last);
    await tester.pumpAndSettle();
    expect(find.text('Suroviny (5 porcí)'), findsOneWidget);
  });

  testWidgets('detail ukáže skutečný celkový čas včetně kynutí', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.recipe('recipe-1'),
      recipes: [
        sampleRecipe().copyWith(
          title: 'Pizza',
          servings: 6,
          yieldUnit: 'ks',
          prepMinutes: 14,
          cookMinutes: 20,
          steps: const [
            RecipeStep(id: 's1', instruction: 'Zadělej těsto.'),
            RecipeStep(id: 's2', instruction: 'Nech kynout 20 hodin.'),
          ],
        ),
      ],
    );
    expect(find.text('Suroviny (6 ks)'), findsOneWidget);
    expect(find.byTooltip('Více kusů'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Celkem'),
      find.byType(Scrollable).first,
      const Offset(0, -250),
    );
    // V záhlaví receptu i v rozpisu času.
    expect(find.text('20 h 34 min'), findsWidgets);
    expect(find.text('Čekání'), findsOneWidget);
    expect(find.text('20 h'), findsOneWidget);
    expect(find.text('34 min'), findsNothing);
  });

  testWidgets('koš: vysypání se nejdřív zeptá', (tester) async {
    await pumpApp(
      tester,
      location: Routes.trash,
      recipes: [
        sampleRecipe().copyWith(deletedAt: DateTime(2026, 11, 1)),
        sampleRecipe(id: 'r2', title: 'Svíčková'),
      ],
    );
    expect(find.text('Žebra BBQ'), findsOneWidget);
    expect(find.text('Svíčková'), findsNothing);
    expect(find.byTooltip('Smazat natrvalo'), findsOneWidget);

    await tester.tap(find.text('Vysypat'));
    await tester.pumpAndSettle();
    expect(find.text('Vysypat koš?'), findsOneWidget);
    expect(find.textContaining('Natrvalo se smaže 1 recept '), findsOneWidget);
    expect(find.textContaining('nejde vrátit'), findsOneWidget);

    await tester.tap(find.text('Zrušit'));
    await tester.pumpAndSettle();
    expect(find.text('Vysypat koš?'), findsNothing);
    expect(find.text('Žebra BBQ'), findsOneWidget);
  });

  testWidgets('prázdný koš tlačítko Vysypat nenabízí', (tester) async {
    await pumpApp(tester, location: Routes.trash, recipes: [sampleRecipe()]);
    expect(find.text('Vysypat'), findsNothing);
  });

  testWidgets('neexistující recept ukáže srozumitelnou zprávu', (tester) async {
    await pumpApp(tester, location: Routes.recipe('nic'));
    expect(find.text('Recept nenalezen'), findsOneWidget);
  });

  testWidgets('obrazovka Více bez připojení ukazuje místní režim', (
    tester,
  ) async {
    await pumpApp(tester, location: Routes.more);
    expect(find.text('Bez účtu'), findsOneWidget);
    expect(
      find.text('Vypnuto – připojení k Supabase není nastavené.'),
      findsOneWidget,
    );
    // Více je záložka: spodní lišta zabere část výšky, položka může být
    // až pod okrajem seznamu.
    await tester.dragUntilVisible(
      find.text('Propojení s ChatGPT'),
      find.byType(ListView),
      const Offset(0, -250),
    );
    expect(find.text('Propojení s ChatGPT'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Koš'),
      find.byType(ListView),
      const Offset(0, -250),
    );
    expect(find.text('Koš'), findsOneWidget);
  });

  testWidgets('menu Více: nástroje do kuchyně a minutka', (tester) async {
    await pumpApp(tester, location: Routes.more);
    for (final label in [
      'Minutka',
      'Co mám doma',
      'Akce v Sušici',
      'Recepty z akcí',
      'Plán vaření',
      'Teploty',
      'Převody',
      'Deník',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(find.text('Minutka'));
    await tester.pumpAndSettle();
    expect(find.text('Rychlý start'), findsOneWidget);
    expect(find.text('Vejce natvrdo'), findsOneWidget);
  });

  testWidgets('recepty z akcí bez uložených akcí poradí, co dělat', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.saleRecipes,
      recipes: [sampleRecipe()],
    );
    expect(
      find.text('Zatím nejsou uložené žádné ověřené akce.'),
      findsOneWidget,
    );
    expect(find.text('Klepni na Najít akce'), findsOneWidget);
    expect(find.text('Najít akce'), findsOneWidget);
  });

  testWidgets('akce bez přihlášení: žádné vymyšlené akce, jen výzva', (
    tester,
  ) async {
    await pumpApp(tester, location: Routes.offers);
    expect(find.text('Akce v Sušici'), findsOneWidget);
    expect(find.text('Letáky se zatím nestáhly.'), findsOneWidget);
    expect(find.text('Zatím žádné uložené akce'), findsOneWidget);
    expect(find.byKey(const ValueKey('add-offer-a1')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('převody: hrnek mouky na gramy', (tester) async {
    await pumpApp(tester, location: Routes.converter);
    expect(find.text('≈ 140 g'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Kolik').first, '2');
    await tester.pump();
    expect(find.text('≈ 280 g'), findsOneWidget);
  });

  testWidgets('co mám doma: najde recept a řekne, co chybí', (tester) async {
    await pumpApp(tester, location: Routes.pantry, recipes: [sampleRecipe()]);
    await tester.enterText(find.byType(TextField).first, 'žebra');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Žebra BBQ'), findsOneWidget);
    expect(
      find.text('Chybí: BBQ omáčka, Hořčice plnotučná'),
      findsOneWidget,
      reason: 'sůl je základ',
    );
  });

  testWidgets(
    'otevřený recept nevypíná obrazovku, po odchodu se uspávání vrátí',
    (tester) async {
      final router = await pumpApp(
        tester,
        location: Routes.recipes,
        recipes: [sampleRecipe()],
      );
      expect(
        screenWake.calls,
        isEmpty,
        reason: 'seznam receptů displej nedrží',
      );

      router.push(Routes.recipe('recipe-1'));
      await tester.pumpAndSettle();
      expect(screenWake.last, isTrue);

      // Menu nad receptem displej nevypne.
      await tester.tap(find.byTooltip('Další možnosti'));
      await tester.pumpAndSettle();
      expect(screenWake.last, isTrue);
      await tester.tapAt(const Offset(10, 600));
      await tester.pumpAndSettle();
      expect(screenWake.last, isTrue);

      // Aplikace v pozadí → běžné uspávání; po návratu znovu zapnuto.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(screenWake.last, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(screenWake.last, isTrue);

      // Jiná obrazovka navrch (správa fotek) → vypnuto, zpět → zapnuto.
      router.push(Routes.recipePhotos('recipe-1'));
      await tester.pumpAndSettle();
      expect(screenWake.last, isFalse);
      router.pop();
      await tester.pumpAndSettle();
      expect(screenWake.last, isTrue);

      // Odchod z receptu → běžné uspávání.
      router.pop();
      await tester.pumpAndSettle();
      expect(screenWake.last, isFalse);
      expect(screenWake.calls, [true, false, true, false, true, false]);
    },
  );

  testWidgets('vypnuté nevypínání obrazovky v nastavení se respektuje', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.recipe('recipe-1'),
      recipes: [sampleRecipe()],
      preferences: {'keep_screen_on': false},
    );
    expect(screenWake.calls, isEmpty);
  });

  testWidgets(
    'přepínač v nastavení je ve výchozím stavu zapnutý a jde vypnout',
    (tester) async {
      await pumpApp(tester, location: Routes.more);
      final tile = find.widgetWithText(
        SwitchListTile,
        'Nevypínat obrazovku při vaření',
      );
      await tester.dragUntilVisible(
        tile,
        find.byType(ListView),
        const Offset(0, -250),
      );
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    },
  );

  testWidgets('kroky postupu jde odškrtnout jako hotové', (tester) async {
    await pumpApp(
      tester,
      location: Routes.recipe('recipe-1'),
      recipes: [sampleRecipe()],
    );
    await tester.tap(find.text('Postup'));
    await tester.pumpAndSettle();
    final step = find.text('Přikryjte alobalem a pečte.');
    await Scrollable.ensureVisible(tester.element(step), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(step);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.tap(find.text('Přikryjte alobalem a pečte.'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });

  testWidgets('správa fotek: druhou fotku jde nastavit jako hlavní', (
    tester,
  ) async {
    List<RecipePhoto>? changed;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          photoStoreProvider.overrideWithValue(
            PhotoStore(Directory.systemTemp),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: PhotoListEditor(
              recipeId: 'r',
              photos: const [
                RecipePhoto(id: 'a'),
                RecipePhoto(id: 'b'),
              ],
              onChanged: (photos) => changed = photos,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Hlavní'), findsOneWidget);
    await tester.tap(find.byTooltip('Možnosti fotky').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nastavit jako hlavní'));
    await tester.pumpAndSettle();
    expect(changed!.map((p) => p.id), ['b', 'a']);
  });

  testWidgets('stav synchronizace bez účtu: jen v telefonu, s vysvětlením', (
    tester,
  ) async {
    await pumpApp(tester, location: Routes.recipes);
    await tester.tap(find.byTooltip('Jen v telefonu'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Připojení k Supabase není nastavené'),
      findsOneWidget,
    );
  });

  group('nákupní seznamy', () {
    final now = DateTime.utc(2026, 11, 15);
    final kure = ShoppingList(
      id: 'l1',
      name: 'Kuře na paprice',
      createdAt: now,
      updatedAt: now,
    );
    final tyden = ShoppingList(
      id: 'l2',
      name: 'Týden',
      householdId: 'rodina',
      createdAt: now,
      updatedAt: now,
    );
    ShoppingItem item(
      String id,
      String name, {
      double? quantity,
      String unit = '',
      bool checked = false,
      String note = '',
      String listId = 'l1',
    }) => ShoppingItem(
      id: id,
      listId: listId,
      name: name,
      quantity: quantity,
      unit: unit,
      checked: checked,
      note: note,
      createdAt: now,
      updatedAt: now,
    );
    final items = [
      item('1', 'Kuřecí stehna s kostí', quantity: 1500, unit: 'g'),
      item('2', 'Cibule', quantity: 300, unit: 'g'),
      item('3', 'Máslo', quantity: 60, unit: 'g', checked: true),
      item('4', 'Sůl', note: 'podle chuti'),
      item('5', 'Mléko', quantity: 1, unit: 'l', listId: 'l2'),
    ];

    testWidgets('záložka Nákupy ukazuje seznamy a kolik zbývá', (tester) async {
      await pumpApp(
        tester,
        location: Routes.shopping,
        shoppingLists: [kure, tyden],
        shoppingItems: items,
      );
      expect(find.text('Nákupy'), findsWidgets);
      expect(find.text('Kuře na paprice'), findsOneWidget);
      expect(find.text('Zbývá koupit 3 z 4'), findsOneWidget);
      expect(find.text('Zbývá koupit 1 z 1'), findsOneWidget);
      expect(find.byIcon(Icons.group_outlined), findsOneWidget);
      expect(find.text('Nový seznam'), findsOneWidget);
    });

    testWidgets('prázdná záložka Nákupy nabídne založení', (tester) async {
      await pumpApp(tester, location: Routes.shopping);
      expect(find.text('Zatím žádný nákupní seznam'), findsOneWidget);
    });

    testWidgets('seznam: kategorie, množství, koupené zvlášť, odstranění', (
      tester,
    ) async {
      await pumpApp(
        tester,
        location: Routes.shoppingList('l1'),
        shoppingLists: [kure, tyden],
        shoppingItems: items,
      );
      // Vyšší displej, ať jsou vidět všechny položky najednou.
      tester.view.physicalSize = const Size(1080, 3300);
      await tester.pumpAndSettle();
      expect(find.text('Kuře na paprice'), findsOneWidget);
      expect(find.text('Maso a ryby'), findsOneWidget);
      expect(find.text('Zelenina a ovoce'), findsOneWidget);
      expect(find.text('Mléčné výrobky a vejce'), findsOneWidget);
      expect(find.text('Koření'), findsOneWidget);
      expect(find.text('1,5 kg'), findsOneWidget);
      expect(find.text('podle chuti'), findsOneWidget);
      expect(
        find.text('Mléko'),
        findsNothing,
        reason: 'patří do jiného seznamu',
      );
      expect(find.text('Odstranit nakoupené (1)'), findsOneWidget);
      expect(find.text('Přidat položku'), findsOneWidget);
      final butter = tester.widget<Text>(find.text('Máslo'));
      expect(butter.style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('nejvýhodnější nákup: kompaktní panel jde skrýt', (
      tester,
    ) async {
      await pumpApp(
        tester,
        location: Routes.shoppingList('l1'),
        shoppingLists: [kure],
        shoppingItems: items,
      );
      expect(
        find.text('Nejvýhodnější nákup – ceny zatím neznám'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Skrýt nejvýhodnější nákup'));
      await tester.pumpAndSettle();
      expect(
        find.text('Nejvýhodnější nákup – ceny zatím neznám'),
        findsNothing,
      );
      expect(
        find.text('Maso a ryby'),
        findsOneWidget,
        reason: 'seznam zůstává',
      );
      await tester.tap(find.byTooltip('Zobrazit nejvýhodnější nákup'));
      await tester.pumpAndSettle();
      expect(
        find.text('Nejvýhodnější nákup – ceny zatím neznám'),
        findsOneWidget,
      );
    });

    testWidgets('klepnutí na nákup otevře úpravu, odškrtnutí je zvlášť', (
      tester,
    ) async {
      await pumpApp(
        tester,
        location: Routes.shoppingList('l1'),
        shoppingLists: [kure],
        shoppingItems: items,
      );
      await tester.tap(find.text('Kuřecí stehna s kostí'));
      await tester.pumpAndSettle();
      expect(find.text('Upravit položku'), findsOneWidget);
      expect(find.text('Přidat fotku'), findsOneWidget);
      expect(
        tester
            .widget<Checkbox>(find.byKey(const ValueKey('shopping-check-1')))
            .value,
        isFalse,
      );
      Navigator.of(tester.element(find.text('Upravit položku'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('shopping-check-1')));
      await tester.pumpAndSettle();
      expect(find.text('Upravit položku'), findsNothing);
    });

    testWidgets('fotka je vidět u položky a v úpravě ji lze odstranit', (
      tester,
    ) async {
      final photo = encodeShoppingPhoto(
        img.encodePng(img.Image(width: 20, height: 20)),
      )!;
      await pumpApp(
        tester,
        location: Routes.shoppingList('l1'),
        shoppingLists: [kure],
        shoppingItems: [items.first.copyWith(photoBase64: photo)],
      );
      final thumbnail = find.byKey(const ValueKey('shopping-photo-1'));
      expect(thumbnail, findsOneWidget);
      await tester.tap(thumbnail);
      await tester.pumpAndSettle();
      expect(find.text('Upravit položku'), findsOneWidget);
      final remove = find.text('Odstranit fotku');
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.text('Přidat fotku'), findsOneWidget);
      expect(find.text('Odstranit fotku'), findsNothing);
    });

    testWidgets('formulář položky odhadne kategorii podle názvu', (
      tester,
    ) async {
      await pumpApp(
        tester,
        location: Routes.shoppingList('l1'),
        shoppingLists: [kure],
        shoppingItems: items,
      );
      await tester.tap(find.text('Přidat položku'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Smetana 31 %');
      await tester.pump();
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Mléčné výrobky a vejce'),
      );
      expect(chip.selected, isTrue);
      expect(find.text('Přidat a další'), findsOneWidget);
    });
  });

  testWidgets('recept s chilli jde zobrazit a uložit bez chilli', (
    tester,
  ) async {
    final hot = sampleRecipe().copyWith(
      ingredients: const [
        Ingredient(id: 'i1', name: 'Vepřová žebra', quantity: 2, unit: 'kg'),
        Ingredient(id: 'i2', name: 'Chilli paprička', quantity: 2, unit: 'ks'),
      ],
    );
    await pumpApp(tester, location: Routes.recipe('recipe-1'), recipes: [hot]);
    final toggle = find.widgetWithText(SwitchListTile, 'Bez chilli');
    await tester.scrollUntilVisible(
      toggle,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.textContaining('Pálivé: Chilli paprička'), findsOneWidget);
    expect(find.textContaining('Chilli paprička'), findsWidgets);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Uložit jako recept bez chilli'), findsOneWidget);
    expect(
      find.textContaining('Zobrazeno bez: Chilli paprička'),
      findsOneWidget,
    );
    expect(find.textContaining('2 ks'), findsNothing);
  });

  testWidgets('Nabídka → Plán vaření otevře plán, ne černou obrazovku', (
    tester,
  ) async {
    final router = await pumpApp(tester, location: Routes.home);
    router.go(Routes.more);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Plán vaření'));
    await tester.tap(find.text('Plán vaření'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Na co mám chuť'), findsOneWidget);
    expect(find.text('Plán'), findsOneWidget);
  });

  testWidgets('Mám chuť má vlastní obrazovku v nabídce i na hlavní', (
    tester,
  ) async {
    final router = await pumpApp(tester, location: Routes.home);
    router.go(Routes.more);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mám chuť'));
    await tester.tap(find.text('Mám chuť'));
    await tester.pumpAndSettle();
    expect(find.text('Na co mám chuť'), findsOneWidget);
    expect(find.byKey(const Key('add-wish')), findsOneWidget);
  });

  testWidgets('přání „Mám chuť“ jde smazat viditelným tlačítkem', (
    tester,
  ) async {
    final wish = MealWish(
      id: 'w1',
      title: 'Domácí máslové rohlíky',
      authorName: 'Marti',
      createdAt: DateTime.utc(2026, 11, 15),
      updatedAt: DateTime.utc(2026, 11, 15),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          wishesProvider.overrideWith((ref) => Stream.value([wish])),
          householdProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(home: Scaffold(body: WishesSection())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Domácí máslové rohlíky'), findsOneWidget);
    await tester.tap(find.byKey(const Key('delete-wish-w1')));
    await tester.pumpAndSettle();
    expect(find.text('Smazat přání?'), findsOneWidget);
    await tester.tap(find.text('Zrušit'));
    await tester.pumpAndSettle();
    expect(find.text('Smazat přání?'), findsNothing);
  });

  testWidgets('Pět záložek: Štítky z Receptů a nástroj z Více se vrátí zpět', (
    tester,
  ) async {
    final router = await pumpApp(tester, location: Routes.recipes);
    String path() => router.routerDelegate.currentConfiguration.uri.path;

    final tags = find.widgetWithText(ActionChip, 'Štítky');
    await tester.ensureVisible(tags);
    await tester.pumpAndSettle();
    await tester.tap(tags);
    await tester.pumpAndSettle();
    expect(find.byType(TagsScreen), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(TagsScreen), findsNothing);
    expect(path(), Routes.recipes);

    await tester.tap(find.text('Více').last);
    await tester.pumpAndSettle();
    expect(path(), Routes.more);
    expect(find.text('Minutka'), findsOneWidget);

    router.go(Routes.home);
    await tester.pumpAndSettle();
    router.push(Routes.timer);
    await tester.pumpAndSettle();
    expect(find.byType(TimerScreen), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(TimerScreen), findsNothing);
    expect(path(), Routes.home);
  });
}
