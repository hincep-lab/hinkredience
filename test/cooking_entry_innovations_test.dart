import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:hinkredience/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/kitchen_providers.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/app/router.dart';
import 'package:hinkredience/core/cooking_services.dart';
import 'package:hinkredience/core/screen_wake.dart';
import 'package:hinkredience/data/docs_repository.dart';
import 'package:hinkredience/data/kitchen_docs.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/data/recipe_repository.dart';
import 'package:hinkredience/features/cooking/cooking_overview.dart';
import 'package:hinkredience/features/cooking/cooking_screen.dart';
import 'package:hinkredience/features/kitchen/diary_entry_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

class _Recipes implements RecipeRepository {
  _Recipes(this.recipe);
  final Recipe recipe;

  @override
  Future<void> markCooked(String id, DateTime at) async {}

  @override
  Future<Recipe?> getById(String id) async => id == recipe.id ? recipe : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Docs implements DocsRepository {
  CookingSession? savedSession;
  final _changes = StreamController<void>.broadcast();
  final _finished = <CookingSession>[];
  int _serial = 0;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<CookingSession>> diary({String? recipeId}) async => [
    for (final s in _finished)
      if (recipeId == null || s.recipeId == recipeId) s,
  ];

  @override
  Future<CookingSession?> session(String id) async =>
      savedSession?.id == id ? savedSession : null;

  @override
  Future<CookingSession?> openSession() async =>
      savedSession?.isFinished == true ? null : savedSession;

  @override
  Future<CookingSession> saveSession(CookingSession updated) async {
    if (updated.isFinished) {
      _finished.removeWhere((s) => s.id == updated.id);
      _finished.add(updated);
    }
    savedSession = updated;
    _changes.add(null);
    return updated;
  }

  @override
  String newId() => 'cook-test-${++_serial}';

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
    // Recept na 4 porce vařený na 4 porce (bez přepočtu na výchozích 6).
    SharedPreferences.setMockInitialValues({'servings.default': 4});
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

  testWidgets(
    'Příště jinak: rozepsaná poznámka se po uložení deníku připomene',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Recept na 4 porce vařený na 4 porce (bez přepočtu na výchozích 6).
      SharedPreferences.setMockInitialValues({'servings.default': 4});
      final prefs = await SharedPreferences.getInstance();
      final recipe = sampleRecipe().copyWith(
        steps: const [RecipeStep(id: 's1', instruction: 'Pečte 20 minut.')],
      );
      final docs = _Docs();
      final quiet = _Quiet();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => context.push(Routes.cook(recipe.id)),
                child: const Text('Začít vařit'),
              ),
            ),
          ),
          GoRoute(
            path: '/cook/:id',
            builder: (context, state) => CookingScreen(recipeId: recipe.id),
          ),
          GoRoute(
            path: '/diary/:id',
            builder: (context, state) =>
                DiaryEntryScreen(sessionId: state.pathParameters['id']!),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            recipeRepositoryProvider.overrideWith(
              (ref) async => _Recipes(recipe),
            ),
            docsRepositoryProvider.overrideWith((ref) async => docs),
            recipeProvider.overrideWith((ref, id) => AsyncData(recipe)),
            sharedPreferencesProvider.overrideWithValue(prefs),
            speakerProvider.overrideWithValue(quiet),
            voiceInputProvider.overrideWithValue(quiet),
            screenWakeProvider.overrideWithValue(_KeepAwake()),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );

      Future<void> start() async {
        await tester.tap(find.text('Začít vařit'));
        await tester.pumpAndSettle();
      }

      const advice = 'Péct o 5 minut déle.';
      await start();
      await tester.tap(find.text('Příště jinak'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'dialog');
      await tester.enterText(find.byType(TextFormField), '  $advice  ');
      await tester.tap(find.text('Uložit poznámku'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'save');
      expect(docs.savedSession?.toImprove, advice);
      expect(await docs.diary(), isEmpty);

      router.pop();
      await tester.pumpAndSettle();
      await start();
      await tester.tap(find.text('Příště jinak'));
      await tester.pumpAndSettle();
      final input = find.byType(EditableText);
      expect(tester.widget<EditableText>(input).controller.text, advice);
      await tester.enterText(input, 'Neuložená změna');
      await tester.tap(find.text('Zrušit'));
      await tester.pumpAndSettle();
      expect(docs.savedSession?.toImprove, advice);

      await tester.tap(find.text('Dokončit'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'finish screen');
      expect(find.text('Zápis do deníku'), findsOneWidget);
      expect(find.text(advice), findsOneWidget);
      await tester.tap(find.text('Uložit do deníku'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'finish save');
      expect((await docs.diary()).single.toImprove, advice);

      await start();
      expect(tester.takeException(), isNull, reason: 'next cook');
      expect(find.text('Příště nezapomeňte'), findsOneWidget);
      expect(find.text(advice), findsOneWidget);
      expect(find.text('Pečte 20 minut.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await docs._changes.close();
    },
  );
}
