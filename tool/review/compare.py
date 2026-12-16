"""V CI vykreslí obě verze nad totožným vzorkem bez produkčního připojení.

Generuje dočasné testy vedle původních. Náhledy používají písmo Roboto
i na tlačítkách, kde Flutter v testovacím prostředí jinak vykreslí obdélníky.
Neběží ve složce sestavení APK a není součástí žádné aplikace.
"""
import os
from pathlib import Path

if os.environ.get("GITHUB_REF") != "refs/heads/codex/hinkredience-kakao-346" or \
        os.environ.get("REVIEW_SCREENS") != "1":
    raise SystemExit("Spouštěj jen v oddělené pracovní kopii snímků.")

# Obě kopie užívají pro nenastavené styly androidové písmo místo testovacího Ahem.
for source in ("core/app_theme", "features/recipes/recipe_detail_screen"):
    p = Path("lib", source + ".dart")
    text = p.read_text()
    for prefix in ("textStyle: const TextStyle(", "textStyle: const WidgetStatePropertyAll(\n            TextStyle("):
        text = text.replace(prefix + "fontSize:", prefix + "fontFamily: 'Roboto', fontSize:")
        text = text.replace(prefix + "fontWeight:", prefix + "fontFamily: 'Roboto', fontWeight:")
    p.write_text(text)

s = Path("test/screenshot_test.dart").read_text()
s = s.replace("import 'dart:async';", """import 'dart:async';
import 'package:hinkredience/data/kitchen_docs.dart';""")
s = s.replace("  SharedPreferences.setMockInitialValues({'greeting_name': 'Pájo'});", """
  final now = DateTime.now();
  final week = weekStart(now);
  final sampleList = ShoppingList(
    id:'basket', name:'Na neděli', createdAt:now, updatedAt:now,
  );
  final sampleItems = [
    ShoppingItem(id:'a', listId:'basket', name:'Brambory', quantity:1.5, unit:'kg', createdAt:now,updatedAt:now),
    ShoppingItem(id:'b', listId:'basket', name:'Kuřecí stehna', quantity:4, unit:'ks', createdAt:now,updatedAt:now),
    ShoppingItem(id:'c', listId:'basket', name:'Smetana', quantity:250, unit:'ml', createdAt:now,updatedAt:now),
    ShoppingItem(id:'d', listId:'basket', name:'Máslo', quantity:100, unit:'g', checked:true, createdAt:now,updatedAt:now),
  ];
  final withPlan = name == 'plan' || name == 'today';
  final planned = [
    if (withPlan) MealPlanEntry(
      id: 'm1', day: dayKey(name == 'today' ? now : week), mealType: MealType.dinner,
      recipeId: 'id0', title: 'Zapečené vepřové s bramborami a smetanou', servings: 3, updatedAt:now,
    ),
  ];
  SharedPreferences.setMockInitialValues({
    'greeting_name': 'Pájo',
    'pantry_items': <String>['kuře','brambory','smetana'],
    'pantry.expiry.v1.smetana': dayKey(now),
    'servingMinute.v1.local.m1': 18*60,
    'hinkulin.motion': false,
  });""")
s = s.replace("shoppingProvider.overrideWith((ref) => Stream.value(const [])),", """
          shoppingProvider.overrideWith((ref) => Stream.value(sampleItems)),
          shoppingListsProvider.overrideWith((ref) => Stream.value([
            ShoppingListSummary(list:sampleList,remaining:3,total:4),
          ])),
          shoppingListProvider.overrideWith((ref,id) => Stream.value(sampleList)),
          shoppingItemsProvider.overrideWith((ref,id) => Stream.value(sampleItems)),
          wishesProvider.overrideWith((ref) => Stream.value(const [])),
          weekPlanProvider.overrideWith((ref,monday) => Stream.value(planned)),
          diaryProvider.overrideWith((ref) => Stream.value(const [])),
          openSessionProvider.overrideWith((ref) => Stream.value(null)),""")
s = s.replace('    await tester.tap(finder);', '''    if(name=='marked') {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
    }
    await tester.tap(finder);''')
# Po výběru filtru je v seznamu nová sada obrázků.
s = s.replace("  final boundary =", """  if (taps.isNotEmpty) {
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final image = element.widget as Image;
        await precacheImage(image.image, element);
      }
    });
    await tester.pumpAndSettle();
  }
  final boundary =""")
s = s.replace("await tester.pumpAndSettle();", """for (var frame = 0; frame < 14; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }""")
s = s.replace('Future<void> _shot(', '''class _FormData extends Fake implements RecipeRepository {
  int serial = 0;
  @override
  String newId() => 'draft-${serial++}';
  @override
  Future<Recipe?> getById(String id) async => _recipes().firstWhere((r) => r.id == id);
  @override
  Future<List<String>> customCategories() async => [];
}
Future<void> _shot(''')
s = s.replace('(ref) => Completer<RecipeRepository>().future,',
    '''(ref) => name == 'newrecipe' || name == 'editrecipe'
        ? Future.value(_FormData()) : Completer<RecipeRepository>().future,''')
s = s.rstrip().removesuffix('}')+"""
  if (File('lib/core/widgets.dart').readAsStringSync().contains('class ChecklistBar')) testWidgets('porovnání po odškrtnutí kroku', (tester) async {
    await _shot(tester, name:'marked', location:Routes.recipe('id0'), logical:const Size(412,891), dpr:2,
      taps:[find.text('Postup'),find.textContaining('Maso nakrájejte na plátky').first]);
    expect(tester.takeException(), isNull);
  });
  for (final (label, route) in [
    ('pantry', Routes.pantry), ('shopping', Routes.shopping),
    ('basket', Routes.shoppingList('basket')), ('plan', Routes.plan),
    ('today', Routes.home), ('tags', Routes.tags), ('favorites', Routes.favorites),
    ('timer',Routes.timer), ('converter',Routes.converter),
    ('thermo',Routes.temperatures), ('hinkulin',Routes.hinkulin),
    ('newrecipe',Routes.newRecipe), ('family',Routes.family),
    ('diary', Routes.diary), ('auth', Routes.auth),
    ('trash', Routes.trash), ('editrecipe', Routes.editRecipe('id0')),
    ('wish', Routes.wishes), ('sale',Routes.saleRecipes),
    ('offers', Routes.offers), ('connect',Routes.connection),
    ('chatgpt',Routes.chatGpt),
  ]) {
    testWidgets('porovnání $label', (tester) async {
      await _shot(tester, name:label, location:route, logical:const Size(412,891), dpr:2);
      expect(tester.takeException(), isNull);
    });
  }
}
"""
Path("test/review_pages_test.dart").write_text(s)
h = Path("test/hinkulin_screens_test.dart").read_text()
h = h.replace("import 'dart:io';", "import 'dart:io';\nimport 'package:flutter/services.dart';")
h = h.replace("const Text('Krok 2 z 5')", "Text('Krok 2 z ${_recipe.steps.length}')")
font = s[s.index('Future<void> _loadFonts()'):s.index('List<Recipe> _recipes()')]
h = h.replace('void main() {', font + 'void main() {\n  setUpAll(_loadFonts);')
Path("test/review_chef_test.dart").write_text(h)

