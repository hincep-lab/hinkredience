import 'package:hinkredience/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/kitchen_providers.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/cooking_services.dart';
import 'package:hinkredience/core/screen_wake.dart';
import 'package:hinkredience/data/docs_repository.dart';
import 'package:hinkredience/data/kitchen_docs.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/data/recipe_repository.dart';
import 'package:hinkredience/features/cooking/cooking_overview.dart';
import 'package:hinkredience/features/cooking/cooking_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

class _Recipes implements RecipeRepository {
  _Recipes(this.recipe);
  final Recipe recipe;

  @override
  Future<Recipe?> getById(String id) async => id == recipe.id ? recipe : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Docs implements DocsRepository {
  CookingSession? savedSession;

  @override
  Future<CookingSession?> openSession() async => savedSession;

  @override
  Future<CookingSession> saveSession(CookingSession updated) async {
    return savedSession = updated;
  }

  @override
  String newId() => 'cook-test';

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

void main() {
  testWidgets('Vaříme spolu: změna dávky a bezpečný skok na jiný krok', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final recipe = sampleRecipe().copyWith(
      steps: const [
        RecipeStep(
          id: 's1',
          instruction: 'Vložte 200 ml BBQ omáčky.',
          ingredientRefs: [StepIngredientRef(index: 1, name: 'BBQ omáčka')],
        ),
        RecipeStep(id: 's2', instruction: 'Přikryjte a pečte.'),
      ],
    );
    final docs = _Docs();
    final quiet = _Quiet();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          recipeRepositoryProvider.overrideWith(
            (ref) async => _Recipes(recipe),
          ),
          docsRepositoryProvider.overrideWith((ref) async => docs),
          recipeProvider.overrideWith(
            (ref, id) => AsyncData(id == recipe.id ? recipe : null),
          ),
          sharedPreferencesProvider.overrideWithValue(prefs),
          diaryReminderProvider.overrideWith((ref, id) => null),
          speakerProvider.overrideWithValue(quiet),
          voiceInputProvider.overrideWithValue(quiet),
          screenWakeProvider.overrideWithValue(_KeepAwake()),
        ],
        child: MaterialApp(home: CookingScreen(recipeId: recipe.id)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Vložte 200 ml BBQ omáčky.'), findsOneWidget);

    await tester.tap(find.byTooltip('Příprava surovin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Změnit dávku'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '8');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Přepočítat'));
    await tester.pumpAndSettle();
    expect(docs.savedSession?.servings, 8);
    expect(
      find.descendant(
        of: find.byType(CookingPrepSheet),
        matching: find.text('BBQ omáčka · 400 ml'),
      ),
      findsOneWidget,
    );

    await tester.tapAt(const Offset(170, 35));
    await tester.pumpAndSettle();
    expect(find.text('Vložte 400 ml BBQ omáčky.'), findsOneWidget);
    await tester.tap(find.text('Přehled kroků'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Krok 2'));
    await tester.pumpAndSettle();
    expect(find.text('Přikryjte a pečte.'), findsOneWidget);
    expect(docs.savedSession?.stepIndex, 1);
    expect(docs.savedSession?.servings, 8);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
