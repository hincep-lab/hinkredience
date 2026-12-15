import 'dart:io';

import 'package:hinkredience/features/home/home_editorial.dart'
    show HomeDishCard;
import 'package:hinkredience/features/hinkulin/hinkulin_clips.dart'
    show hinkulinClips;
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/router.dart';
import 'package:hinkredience/core/app_colors.dart';
import 'package:hinkredience/core/material.dart';
import 'package:hinkredience/core/recipe_groups.dart';
import 'package:hinkredience/data/kitchen_docs.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_settings.dart';
import 'package:hinkredience/features/kitchen/serving_time.dart';

import 'package:hinkredience/core/sale_dishes.dart';
import 'package:hinkredience/core/widgets.dart'
    show ChecklistBar, dishIllustration;
import 'package:hinkredience/features/hinkulin/hinkulin_widgets.dart'
    show HinkulinRecipeButton, HinkulinReaction;
import 'package:hinkredience/features/hinkulin/hinkulin_player.dart';

import 'support.dart';
import 'widget_test.dart' show pumpApp;

void main() {
  test('Čas podávání odečte práci i čekání', () {
    final at = DateTime(2026, 12, 14, 18);
    expect(startCaption(at, 80), 'Začni v 16:40');
    expect(cookingStart(at, 80), DateTime(2026, 12, 14, 16, 40));
  });

  test('Přes půlnoc ukáže i den začátku', () {
    final at = DateTime(2027, 1, 1, 0, 10);
    expect(cookingStart(at, 50), DateTime(2026, 12, 31, 23, 20));
    expect(startCaption(at, 50), contains('31.'));
    expect(startCaption(at, 50), endsWith('23:20'));
    expect(cookingStart(at, 2880), DateTime(2026, 12, 30, 0, 10));
  });

  test('Neznámá délka nevyrobí vymyšlený čas začátku', () {
    expect(cookingStart(DateTime(2026), 0), isNull);
    expect(cookingStart(DateTime(2026), -1), isNull);
  });

  test('Hodiny patří ke konkrétnímu jídlu a nemění poznámku', () {
    final entry = MealPlanEntry(
      id: 'm1',
      day: '2026-12-19',
      mealType: MealType.lunch,
      note: 'přidat knedlík',
      updatedAt: DateTime(2026),
    );
    expect(servingTime(entry, {'m1': 729}), DateTime(2026, 12, 19, 12, 9));
    expect(servingTime(entry, {'m1': 0}), DateTime(2026, 12, 19));
    expect(servingTime(entry, {'m2': 60}), isNull);
    expect(servingTime(entry, {'m1': 1440}), isNull);
    expect(servingTime(entry, {'m1': -1}), isNull);
    expect(entry.note, 'přidat knedlík');
  });

  test(
    'Běžné písmo na všech čtyřech podkladech má kontrast aspoň 4,5 ku 1',
    () {
      double ratio(Color lighter, Color darker) =>
          (lighter.computeLuminance() + .05) /
          (darker.computeLuminance() + .05);
      for (final bg in [
        AppColors.background,
        AppColors.backgroundSecondary,
        AppColors.card,
        AppColors.cardRaised,
      ]) {
        for (final fg in [
          AppColors.text,
          AppColors.textSecondary,
          AppColors.textMuted,
          AppColors.copperGold,
        ]) {
          expect(ratio(fg, bg), greaterThanOrEqualTo(4.5));
        }
      }
      expect(
        ratio(AppColors.copper, AppColors.onAccent),
        greaterThanOrEqualTo(4.5),
      );
    },
  );

  test('Původní Hinkulín nemění stupně aktivity, hlas ani vypnutí pohybu', () {
    const current = HinkulinSettings(motion: false, voice: false);
    final old = current.copyWith(portrait: false);
    expect(old.portrait, isFalse);
    expect(old.mode, current.mode);
    expect(old.copyWith(jokes: false).portrait, isFalse);
    expect(old.copyWith(portrait: true).moves, isFalse);
    expect(old.voice, isFalse);
  });

  test(
    'Po práci končí na čtyřiceti minutách a vynechá koš i neznámou délku',
    () {
      const f = RecipeFilters(times: {TimeFilter.upTo40});
      final r = Recipe(
        id: 'a',
        title: 'Rychlý oběd',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(f.matches(r.copyWith(totalMinutes: 40)), isTrue);
      expect(f.matches(r.copyWith(totalMinutes: 41)), isFalse);
      expect(f.matches(r), isFalse);
      expect(
        f.matches(r.copyWith(totalMinutes: 23, deletedAt: DateTime(2026))),
        isFalse,
      );
    },
  );

  testWidgets('Zkratka Po práci přímo z domů vybere krátké jídlo', (
    tester,
  ) async {
    final quick = Recipe(
      id: 'a',
      title: 'Krátký oběd',
      totalMinutes: 28,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    await pumpApp(
      tester,
      location: Routes.home,
      recipes: [quick, sampleRecipe()],
    );
    final tile = find.byKey(const Key('quick-Po práci'));
    await tester.dragUntilVisible(
      tile,
      find.byKey(const Key('home-scroll')),
      const Offset(0, -160),
    );
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Nalezeno: 1 recept'), findsOneWidget);
    expect(find.text('Krátký oběd'), findsOneWidget);
    expect(find.text('Žebra BBQ'), findsNothing);
  });

  testWidgets('Po datu se surovina neztratí, ale není započítaná jako doma', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.pantry,
      recipes: [sampleRecipe()],
      preferences: {
        'pantry_items': <String>['žebra'],
        'pantry.expiry.v1.žebra': '2000-01-01',
      },
    );
    expect(find.text('žebra · po datu'), findsOneWidget);
    expect(find.text('Žádný recept se nenašel'), findsOneWidget);
    await tester.tap(find.text('Odebrat datum spotřeby'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('žebra · po datu').last);
    await tester.pumpAndSettle();
    expect(find.text('Žebra BBQ'), findsOneWidget);
  });
  testWidgets('Zásoby navrhnou jen chybějící položky a jde vrátit vše', (
    tester,
  ) async {
    await pumpApp(
      tester,
      location: Routes.pantry,
      recipes: [sampleRecipe()],
      preferences: {
        'pantry_items': <String>['žebra'],
      },
    );
    final cart = find.byTooltip('Nakoupit chybějící suroviny');
    await tester.ensureVisible(cart);
    await tester.pumpAndSettle();
    await tester.tap(cart);
    await tester.pumpAndSettle();
    expect(find.text('Doma · 2 z 4'), findsOneWidget);
    expect(find.text('Přidat 2 suroviny'), findsOneWidget);
    final restore = find.text('Zahrnout vše');
    await tester.ensureVisible(restore);
    await tester.pumpAndSettle();
    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(find.text('Přidat 4 suroviny'), findsOneWidget);
    expect(find.text('Zahrnout vše'), findsNothing);
  });
  testWidgets('Zobrazení sdílejí obě záložky a hledání zůstane', (
    tester,
  ) async {
    final recipe = sampleRecipe().copyWith(isFavorite: true);
    await pumpApp(tester, location: Routes.recipes, recipes: [recipe]);
    await tester.enterText(find.byType(TextField), 'zebra');
    await tester.pumpAndSettle();
    expect(find.text('Ilustrační'), findsOneWidget);
    expect(find.text('4 porce'), findsOneWidget);
    expect(find.byTooltip('Nový recept'), findsOneWidget);
    await tester.tap(find.byTooltip('Zobrazit mřížku'));
    await tester.pumpAndSettle();
    expect(find.text('zebra'), findsOneWidget);
    expect(find.text(recipe.title), findsOneWidget);
    await tester.tap(find.text('Oblíbené').last);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Zobrazit seznam'), findsOneWidget);
    await tester.tap(find.byTooltip('Zobrazit seznam'));
    await tester.pumpAndSettle();
    expect(find.text('4 porce'), findsOneWidget);
    expect(find.text('Ilustrační'), findsOneWidget);
    await tester.tap(find.text(recipe.title));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start-cooking')), findsOneWidget);
  });

  testWidgets('Uložená mřížka a dlouhý název na malém telefonu', (
    tester,
  ) async {
    final recipe = sampleRecipe(title: 'Žebra s bramborami a pečenou zeleninou')
        .copyWith(isFavorite: true, rating: 4.5);
    await pumpApp(
      tester,
      location: Routes.favorites,
      recipes: [recipe],
      preferences: {'recipes.grid.v1': true},
    );
    tester.view.physicalSize = const Size(960, 1920);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Zobrazit seznam'), findsOneWidget);
    await tester.tap(find.byTooltip('Zobrazit seznam'));
    await tester.pumpAndSettle();
    final title = tester.widget<Text>(find.text(recipe.title));
    expect(title.maxLines, isNull);
    expect(find.text('4,5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final portrait in [true, false]) {
    testWidgets('Portrét respektuje nastavení v detailu: $portrait', (
      tester,
    ) async {
      final recipe = sampleRecipe();
      await pumpApp(
        tester,
        location: Routes.recipe(recipe.id),
        recipes: [recipe],
        preferences: {'hinkulin.portrait': portrait, 'hinkulin.motion': false},
      );
      final icon = tester.widget<Image>(
        find.descendant(
          of: find.byKey(const Key('hinkulin-recipe')),
          matching: find.byType(Image),
        ),
      );
      expect(
        (icon.image as AssetImage).assetName,
        portrait
            ? 'assets/images/portrait-still.webp'
            : 'assets/hinkulin/hinkulin.webp',
      );
    });
  }
  testWidgets('Při nákupu jde skrýt i vrátit hotové bez smazání', (
    tester,
  ) async {
    final date = DateTime(2026);
    final list = ShoppingList(
      id: 'one',
      name: 'Pátek',
      createdAt: date,
      updatedAt: date,
    );
    final items = [
      for (final name in ['Máslo', 'Brambory'])
        ShoppingItem(
          id: name,
          listId: list.id,
          name: name,
          createdAt: date,
          updatedAt: date,
          checked: name == 'Máslo',
        ),
    ];
    await pumpApp(
      tester,
      location: Routes.shoppingList(list.id),
      shoppingLists: [list],
      shoppingItems: items,
    );
    expect(find.text('Máslo'), findsOneWidget);
    await tester.tap(find.text('Jen chybějící'));
    await tester.pumpAndSettle();
    expect(find.text('Máslo'), findsNothing);
    expect(find.text('Brambory'), findsOneWidget);
    expect(find.text('Odstranit nakoupené (1)'), findsNothing);
    await tester.tap(find.text('Ukázat vše'));
    await tester.pumpAndSettle();
    expect(find.text('Máslo'), findsOneWidget);
    expect(find.text('Zbývá koupit 1 z 2'), findsOneWidget);
  });

  testWidgets('Košík a záložky zůstanou dostupné po posunu', (tester) async {
    final r = sampleRecipe().copyWith(
      ingredients: [
        for (var i = 1; i <= 30; i++)
          Ingredient(id: 'i$i', name: 'Přísada $i', quantity: 1, unit: 'g'),
      ],
    );
    await pumpApp(tester, location: Routes.recipe(r.id), recipes: [r]);
    await tester.ensureVisible(find.text('Přísada 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Přísada 1'));
    await tester.pumpAndSettle();
    expect(find.text('Mám doma 1/30'), findsOneWidget);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -920),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('quick-shopping')).hitTestable(),
      findsOneWidget,
    );
    expect(find.text('Postup').hitTestable(), findsOneWidget);
    expect(find.text('Mám doma 1/30').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Postup'));
    await tester.pumpAndSettle();
    expect(find.text('Hotovo 0/2').hitTestable(), findsOneWidget);
    await tester.tap(find.text(r.steps.first.instruction));
    await tester.pumpAndSettle();
    expect(find.text('Hotovo 1/2'), findsOneWidget);
    await tester.tap(find.text('Suroviny'));
    await tester.pumpAndSettle();
    expect(find.text('Mám doma 1/30').hitTestable(), findsOneWidget);
  });

  testWidgets('Rychlý košík vynechá suroviny označené doma', (tester) async {
    final recipe = sampleRecipe();
    await pumpApp(
      tester,
      location: Routes.recipe(recipe.id),
      recipes: [recipe],
    );
    await tester.ensureVisible(find.text('Vepřová žebra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vepřová žebra'));
    await tester.pumpAndSettle();
    expect(find.text('Mám doma 1/4'), findsOneWidget);
    await tester.tap(find.byKey(const Key('quick-shopping')));
    await tester.pumpAndSettle();
    expect(find.text('Doma · 1 z 4'), findsOneWidget);
    expect(find.text('Přidat 3 suroviny'), findsOneWidget);
    await tester.tap(find.text('Zahrnout vše'));
    await tester.pumpAndSettle();
    expect(find.text('Přidat 4 suroviny'), findsOneWidget);
  });

  test('Ilustrace jen pro známá jídla, s předností vlastních fotek', () {
    var serial = 0;
    final dishes = allSaleDishes
        .map(
          (dish) => dishToRecipe(
            dish,
            newId: () => '${serial++}',
            now: DateTime(2026),
          ),
        )
        .toList();
    final known = dishes.where((r) => dishIllustration(r) != null).toList();
    expect(known, hasLength(allSaleDishes.length));
    expect(known.map(dishIllustration).toSet(), hasLength(57));
    for (final r in known) {
      expect(
        dishIllustration(r.copyWith(photos: const [RecipePhoto(id: 'own')])),
        isNull,
      );
      expect(
        dishIllustration(
          r.copyWith(ingredients: r.ingredients.reversed.toList()),
        ),
        dishIllustration(r),
      );
      final edited = Recipe.fromJson(
        r.copyWith(title: 'Jiný název', ingredients: const []).toJson(),
      );
      expect(dishIllustration(edited), dishIllustration(r));
      expect(r.photos, isEmpty);
    }
    expect(dishIllustration(sampleRecipe(title: 'Hovězí guláš')), isNull);
  });

  testWidgets('Při vaření pozná další činnost a dokončení lze vrátit', (
    tester,
  ) async {
    final r = sampleRecipe().copyWith(
      steps: const [
        RecipeStep(id: 'p', instruction: 'Připravte suroviny.'),
        RecipeStep(id: 's', instruction: 'Promíchejte omáčku.'),
      ],
    );
    await pumpApp(tester, location: Routes.recipe(r.id), recipes: [r]);
    await tester.tap(find.text('Postup'));
    await tester.pumpAndSettle();
    (int, String)? cue() => tester
        .widget<HinkulinRecipeButton>(find.byType(HinkulinRecipeButton))
        .cue;
    expect(cue(), isNull);
    await tester.tap(find.text(r.steps.first.instruction));
    await tester.pump();
    expect(cue(), (1, 'stir'));
    final player = tester.widget<HinkulinPlayer>(find.byType(HinkulinPlayer));
    expect(player.playOnce, isTrue);
    await tester.ensureVisible(find.text(r.steps.last.instruction));
    await tester.pump();
    await tester.tap(find.text(r.steps.last.instruction));
    await tester.pump();
    expect(cue(), (2, 'celebrate'));
    expect(find.text('Hotovo 2/2'), findsOneWidget);
    await tester.tap(find.text(r.steps.last.instruction));
    await tester.pumpAndSettle();
    expect(cue(), isNull);
    expect(find.text('Hotovo 1/2'), findsOneWidget);
  });

  for (final mode in ['active', 'quiet', 'off']) {
    testWidgets('Odškrtnutí v režimu $mode', (tester) async {
      final r = sampleRecipe();
      await pumpApp(
        tester,
        location: Routes.recipe(r.id),
        recipes: [r],
        preferences: {'hinkulin.mode': mode},
      );
      await tester.ensureVisible(find.text('Vepřová žebra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vepřová žebra'));
      await tester.pump();
      expect(find.text('Mám doma 1/4'), findsOneWidget);
      expect(
        find.byKey(const Key('hinkulin-recipe')),
        mode == 'off' ? findsNothing : findsOneWidget,
      );
      final player = find.descendant(
        of: find.byType(HinkulinReaction),
        matching: find.byType(HinkulinPlayer),
      );
      expect(player, mode == 'active' ? findsOneWidget : findsNothing);
      if (mode == 'active') {
        expect(tester.widget<HinkulinPlayer>(player).clip, 'wink');
      }
      await tester.tap(find.text('Vepřová žebra'));
      await tester.pumpAndSettle();
      expect(find.text('Mám doma 0/4'), findsOneWidget);
      expect(player, findsNothing);
    });
  }

  testWidgets('Omezení pohybu vypustí přechody a zachová výsledek', (
    tester,
  ) async {
    Widget probe(bool reduced, double value) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Material(
          child: ChecklistBar(
            value: value,
            color: AppColors.success,
            background: AppColors.outline,
            height: 6,
          ),
        ),
      ),
    );
    double? progress() => tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
        .value;
    await tester.pumpWidget(probe(false, 0));
    await tester.pumpWidget(probe(false, 1));
    await tester.pump(const Duration(milliseconds: 90));
    expect(progress(), allOf(greaterThan(0), lessThan(1)));
    await tester.pumpWidget(probe(true, .25));
    expect(progress(), .25);
    await tester.pumpWidget(probe(true, 1));
    expect(progress(), 1);
  });

  testWidgets('Míchání v liště se dokončí jednou i bez pohybu', (tester) async {
    var count = 0;
    Widget sample(bool once) => Directionality(
      textDirection: TextDirection.ltr,
      child: HinkulinPlayer(
        clip: 'stir',
        size: 36,
        animate: false,
        playOnce: once,
        onFinish: () => count++,
      ),
    );
    await tester.pumpWidget(sample(false));
    expect(count, 0);
    await tester.pumpWidget(sample(true));
    await tester.pumpWidget(sample(true));
    expect(count, 1);
  });

  test('Každá reakce zachová zvolenou podobu Hinkulína', () {
    for (final clip in hinkulinClips) {
      expect(chefAsset(clip, portrait: false), clip.asset);
      final file = chefAsset(clip, portrait: true);
      expect(file, startsWith('assets/images/'));
      expect(File(file).existsSync(), isTrue, reason: clip.id);
      if (clip.id != 'idle') {
        expect(file, isNot(endsWith('portrait-idle.webp')), reason: clip.id);
      }
    }
  });

  test('Všechna jídla mají platný vlastní WebP včetně bramborového guláše', () {
    var id = 0;
    for (final dish in allSaleDishes) {
      final r = dishToRecipe(dish, newId: () => '${id++}', now: DateTime(2026));
      final file = dishIllustration(r)!;
      expect(file, 'assets/images/dish-${dish.id}.webp');
      expect(
        String.fromCharCodes(File(file).readAsBytesSync().sublist(8, 12)),
        'WEBP',
      );
    }
  });

  testWidgets('Domácí recept bez fotky má označený obrázek kategorie', (
    tester,
  ) async {
    await pumpApp(tester, location: Routes.home, recipes: [sampleRecipe()]);
    expect(find.textContaining("Ilustrační"), findsWidgets);
    final card = find.byType(HomeDishCard);
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.byType(Image)),
      findsOneWidget,
    );
  });
}
