import 'package:hinkredience/core/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/features/cooking/cooking_overview.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('příprava: množství, odškrtnutí, zbývající a obnovení', (
    tester,
  ) async {
    // Recept na 4 porce vařený na 4 porce (bez přepočtu na výchozích 6).
    SharedPreferences.setMockInitialValues({'servings.default': 4});
    final prefs = await SharedPreferences.getInstance();
    final recipe = sampleRecipe();
    Ingredient? adjusted;
    Widget sheet({String session = 'one', double servings = 8}) => _host(
      CookingPrepSheet(
        key: ValueKey((session, servings)),
        recipe: recipe,
        servings: servings,
        sessionId: session,
        preferences: prefs,
        onAdjust: (ingredient) => adjusted = ingredient,
      ),
    );
    final ribs = find.byKey(const ValueKey('prep-i1'));
    final checkbox = find.descendant(
      of: ribs,
      matching: find.byType(CheckboxListTile),
    );

    await tester.pumpWidget(sheet());
    expect(find.text('8 porcí'), findsOneWidget);
    expect(find.text('Vepřová žebra · 4 kg'), findsOneWidget);
    expect(find.text('Připraveno 0 z 4'), findsOneWidget);
    await tester.tap(find.text('Vepřová žebra · 4 kg'));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(checkbox).value, true);
    expect(find.text('Připraveno 1 z 4'), findsOneWidget);

    await tester.tap(find.text('Jen zbývající'));
    await tester.pumpAndSettle();
    expect(ribs, findsNothing);
    expect(find.text('BBQ omáčka · 400 ml'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(sheet());
    expect(tester.widget<CheckboxListTile>(checkbox).value, true);

    await tester.tap(find.byTooltip('Přepočítat podle Vepřová žebra'));
    await tester.pumpAndSettle();
    expect(adjusted?.id, 'i1');
    expect(tester.widget<CheckboxListTile>(checkbox).value, true);

    // Dvojnásobný počet porcí už má jiné množství. Nové vaření je nezávislé.
    await tester.pumpWidget(sheet(servings: 4));
    expect(find.text('Vepřová žebra · 2 kg'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(checkbox).value, false);
    await tester.pumpWidget(sheet(session: 'two'));
    expect(tester.widget<CheckboxListTile>(checkbox).value, false);
  });

  testWidgets('přehled kroků: přepočtené suroviny, časy a výběr kroku', (
    tester,
  ) async {
    final recipe = sampleRecipe().copyWith(
      steps: const [
        RecipeStep(
          id: 's1',
          instruction: 'Vložte 200 ml BBQ omáčky.',
          ingredientRefs: [StepIngredientRef(index: 1, name: 'BBQ omáčka')],
        ),
        RecipeStep(
          id: 's2',
          instruction: 'V troubě pečte 30 minut.',
          durationMinutes: 30,
          temperatureC: 150,
        ),
      ],
    );
    int? selected;
    await tester.pumpWidget(
      _host(
        CookingStepsSheet(
          recipe: recipe,
          servings: 8,
          currentIndex: 0,
          onSelect: (index) => selected = index,
        ),
      ),
    );
    expect(find.text('Krok 1 · Teď vaříte'), findsOneWidget);
    expect(find.text('Vložte 400 ml BBQ omáčky.'), findsOneWidget);
    expect(find.text('BBQ omáčka · 400 ml'), findsOneWidget);
    expect(find.text('V troubě pečte 30 minut.'), findsOneWidget);
    expect(find.textContaining('150 °C'), findsOneWidget);
    await tester.tap(find.text('Krok 2'));
    expect(selected, 1);
  });

  test('přesná dávka a identita suroviny určují odškrtnutí', () {
    const item = Ingredient(
      id: 'i1',
      name: 'Skořice',
      quantity: 0.1,
      unit: 'g',
    );
    expect(
      cookingPrepToken(item, from: 4, to: 4),
      isNot(cookingPrepToken(item, from: 4, to: 4.1)),
    );
    expect(
      cookingPrepToken(item, from: 4, to: 4),
      isNot(cookingPrepToken(item.copyWith(id: 'i2'), from: 4, to: 4)),
    );
  });
}
