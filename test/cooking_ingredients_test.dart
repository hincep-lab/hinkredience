import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/app_config.dart';
import 'package:hinkredience/app/kitchen_providers.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/material.dart';
import 'package:hinkredience/core/ratios.dart';
import 'package:hinkredience/data/docs_repository.dart';
import 'package:hinkredience/data/kitchen_docs.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/data/recipe_repository.dart';
import 'package:hinkredience/features/cooking/cooking_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const items = [
  Ingredient(id: 'f', name: 'Hladká mouka', quantity: 250, unit: 'g'),
  Ingredient(id: 'm', name: 'Mléko', quantity: 275, unit: 'ml'),
  Ingredient(id: 'e', name: 'Vejce', quantity: 2, unit: 'ks'),
  Ingredient(id: 'b', name: 'Máslo', quantity: 30, unit: 'g'),
  Ingredient(id: 'c', name: 'Cukr', quantity: 20, unit: 'g'),
  Ingredient(id: 'p', name: 'Kypřicí prášek', quantity: 10, unit: 'g'),
  Ingredient(id: 's', name: 'Sůl', quantity: 2, unit: 'g'),
  Ingredient(id: 'o', name: 'Neutrální olej na pánev'),
];

const steps = [
  RecipeStep(
    id: '1',
    instruction: 'Smíchej mouku s kypřicím práškem a solí. V druhé míse prošlehej žloutky s mlékem, cukrem a zchladlým rozpuštěným máslem.',
  ),
  RecipeStep(
    id: '2',
    instruction: 'Bílky vyšlehej do měkkého až středně pevného sněhu. K žloutkové směsi krátce vmíchej mouku. Nakonec stěrkou ve dvou dávkách zlehka zapracuj sníh. Těsto nepřešlehej.',
  ),
  RecipeStep(
    id: '3',
    instruction: 'Hned dávej malé dávky těsta na lehce naolejovanou pánev.',
  ),
];

final recipe = Recipe(
  id: 'p',
  title: 'Nadýchané máslové lívance',
  servings: 14,
  yieldUnit: 'ks',
  ingredients: items,
  steps: steps,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

class _Recipes extends Fake implements RecipeRepository {
  @override
  Future<Recipe?> getById(String id) async => recipe;
}

class _Sessions extends Fake implements DocsRepository {
  @override
  Future<CookingSession?> openSession() async => null;
  @override
  DateTime now() => DateTime.now().toUtc();
  @override
  String newId() => 'session';
  @override
  Future<CookingSession> saveSession(CookingSession session) async => session;
}

void main() {
  test('dvě mísy, částečné přiřazení a běžný krok bez skupin', () {
    final groups = cookingGroups(
      steps.first.copyWith(
        ingredientRefs: const [
          StepIngredientRef(index: 0, name: 'Hladká mouka'),
        ],
      ),
      items,
    );
    expect(groups.map((g) => g.title), ['Suchá část', 'Mokrá část']);
    expect(groups.first.items.map((i) => i.id), ['f', 'p', 's']);
    expect(groups.last.items.map((i) => i.id), ['m', 'e', 'b', 'c']);
    expect(cookingGroups(steps.last, items).single.title, isNull);
    expect(cookingGroups(steps.last, items).single.items, [items.last]);
    expect(
      cookingGroups(
        const RecipeStep(id: 'x', instruction: 'Nech odležet.'),
        items,
      ).single.items,
      isEmpty,
    );
  });

  test('obě části sdílejí i půlenou dávku vajec', () {
    final both = cookingGroups(
      const RecipeStep(id: 's', instruction: 'Odděl žloutky a bílky.'),
      items,
    ).single;
    expect(both.items, [items[2]]);
    expect(
      cookingIngredientLabel(both.items.single, both.text, 14, 10.5),
      'Vejce · 1 ½ ks · žloutky a bílky z těchto vajec',
    );
  });

  for (final servings in [14.0, 20.0, 7.0]) {
    testWidgets('obrazovka vaření a přechod na bílky pro $servings ks', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appConfigProvider.overrideWithValue(AppConfig.load(prefs)),
            recipeProvider(recipe.id)
                .overrideWithValue(AsyncValue.data(recipe)),
            recipeRepositoryProvider.overrideWith((ref) async => _Recipes()),
            docsRepositoryProvider.overrideWith((ref) async => _Sessions()),
            diaryReminderProvider(recipe.id).overrideWithValue(null),
          ],
          child: MaterialApp(
            home: CookingScreen(recipeId: recipe.id, servings: servings),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Dávka: ${servings.toInt()} ks'), findsOneWidget);
      expect(find.text(steps.first.instruction), findsOneWidget);
      Future<void> readLabel(String label) async {
        final finder = find.text(label);
        final scrollable = tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        final scroll = scrollable.position;
        scroll.jumpTo(0);
        await tester.pump();
        while (finder.evaluate().isEmpty && scroll.extentAfter > 0) {
          scroll.jumpTo((scroll.pixels + 100).clamp(0, scroll.maxScrollExtent));
          await tester.pump();
        }
        expect(finder, findsOneWidget, reason: label);
        await tester.ensureVisible(finder);
        await tester.pump();
      }

      await readLabel('Suchá část');
      final amounts = switch (servings) {
        20 => ['355 g', '395 ml', '3 ks', '43 g', '29 g', '14 g', '3 g'],
        7 => ['125 g', '140 ml', '1 ks', '15 g', '10 g', '5 g', '1 g'],
        _ => ['250 g', '275 ml', '2 ks', '30 g', '20 g', '10 g', '2 g'],
      };
      for (final i in [0, 5, 6, 1, 2, 3, 4]) {
        if (i == 1) await readLabel('Mokrá část');
        final extra = i == 2 ? ' · žloutky z těchto vajec' : '';
        await readLabel('${items[i].name} · ${amounts[i]}$extra');
      }
      await tester.tap(find.text('Další krok'));
      await tester.pump();
      expect(find.text(steps[1].instruction), findsOneWidget);
      await readLabel('Vejce · ${amounts[2]} · bílky z těchto vajec');
      expect(find.text('Mokrá část'), findsNothing);
      await tester.tap(find.text('Další krok'));
      await tester.pump();
      expect(find.text(items.last.name), findsOneWidget);
      expect(find.text('Dokončit'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
