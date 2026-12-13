import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/recipe_pairings.dart';

import 'support.dart';

void main() {
  test('příloha a dip odkazují na uložený recept, chybějící je jen tip', () {
    final nuggets = sampleRecipe(
      id: 'n',
      title: 'Kuřecí nugetky',
      category: 'Drůbež',
    );
    final fries = sampleRecipe(
      id: 'f',
      title: 'Domácí hranolky',
      category: 'Přílohy',
    );
    final matchingDip = sampleRecipe(
      id: 'b',
      title: 'Belgická omáčka',
      category: 'Dipy',
    );
    final misleadingMain = sampleRecipe(
      id: 'm',
      title: 'Domácí hranolky s kuřetem',
      category: 'Drůbež',
    );
    final deleted = sampleRecipe(
      id: 'd',
      title: 'Čedarový dip',
      category: 'Dipy',
    ).copyWith(deletedAt: DateTime.utc(2026));
    final result = pairingsFor(nuggets, [
      nuggets,
      misleadingMain,
      matchingDip,
      fries,
      deleted,
    ]);
    expect(result.first.recipeId, fries.id);
    expect(
      result.where((p) => p.kind == PairingKind.dip).first.recipeId,
      matchingDip.id,
    );
    expect(
      result.singleWhere((p) => p.title == 'Čedarový dip').recipeId,
      isNull,
    );
    expect(
      result.map((p) => p.recipeId),
      isNot(contains(anyOf(nuggets.id, misleadingMain.id, deleted.id))),
    );
  });

  test('relevantní kombinace pro guláš, kuře na paprice a lososa', () {
    List<String> titles(String title) => pairingsFor(
      sampleRecipe(title: title),
      const [],
    ).map((p) => p.title).toList();
    expect(titles('Vepřový guláš'), contains('Houskový knedlík'));
    expect(titles('Kuře na paprice'), ['Dušená rýže', 'Těstoviny']);
    expect(titles('Pečený losos'), contains('Pažitkový dip s koprem'));
    expect(titles('Muffiny'), isEmpty);
    expect(titles('Svíčková se zeleninou'), isNot(contains('Belgická omáčka')));
  });

  test('už uvedenou přílohu neopakuje, chybějící dip doplní', () {
    final fish = sampleRecipe(
      title: 'Pečený losos s bramborem',
      category: 'Ryby',
    );
    final items = pairingsFor(fish, const []);
    expect(items.map((p) => p.kind), everyElement(PairingKind.dip));
    expect(items.single.title, 'Pažitkový dip s koprem');
  });

  test('stačí vlastní omáčka, při uvedené příloze bez dalších návrhů', () {
    final dish =
        sampleRecipe(
          title: 'Kuřecí stehna na medu a hořčici',
          category: 'Omáčky',
        ).copyWith(
          description: 'Hodí se k tomu: Bramborová kaše a vlastní omáčka, další dip není potřeba.',
        );
    expect(pairingsFor(dish, const []), isEmpty);
  });

  test('existující doporučení v popisu nabízí jen jako funkční odkaz', () {
    final dish =
        sampleRecipe(
          id: 'n',
          title: 'Kuřecí nugetky',
          category: 'Drůbež',
        ).copyWith(
          description: 'Hodí se k tomu: Hranolky a lžíce belgické omáčky.',
        );
    final belgian = sampleRecipe(
      id: 'b',
      title: 'Belgická omáčka',
      category: 'Dipy',
    );
    final fries = sampleRecipe(
      id: 'f',
      title: 'Domácí hranolky z fritézy',
      category: 'Přílohy',
    );
    expect(pairingsFor(dish, [dish, fries, belgian]).map((p) => p.recipeId), [
      'f',
      'b',
    ]);
    expect(pairingsFor(dish, const []), isEmpty);
  });

  test('doplní běžná jídla, nezamění hlavní jídlo za přílohu', () {
    final chicken = sampleRecipe(
      id: 'm',
      title: 'Jemné kung pao',
      category: 'Drůbež',
    );
    final riceDish = sampleRecipe(
      id: 'j',
      title: 'Rýže s hovězím',
      category: 'Těstoviny a rýže',
    );
    final riceSide = sampleRecipe(
      id: 'r',
      title: 'Dušená rýže',
      category: 'Přílohy',
    );
    expect(pairingsFor(chicken, [riceDish, riceSide]).single.recipeId, 'r');
    expect(pairingsFor(chicken, [riceDish]).single.recipeId, isNull);
    expect(
      pairingsFor(
        sampleRecipe(title: 'Pochoutkový salát', category: 'Lahůdky'),
        const [],
      ).single.title,
      'Veka nebo rohlík',
    );
    expect(
      pairingsFor(
        sampleRecipe(title: 'Bramborový guláš s klobásou'),
        const [],
      ).single.title,
      'Čerstvý chléb',
    );
  });

  test('nově přidaný recept získá tip podle kategorie bez ručního štítku', () {
    final newDish = sampleRecipe(
      title: 'Nedělní rolka s rozmarýnem',
      category: 'Drůbež a králík',
    );
    final rice = sampleRecipe(
      id: 'r',
      title: 'Dušená rýže',
      category: 'Přílohy',
    );
    final mustard = sampleRecipe(
      id: 'h',
      title: 'Medovo-hořčičný dip',
      category: 'Dipy',
    );
    final choices = pairingsFor(newDish, [rice, mustard]);
    expect(choices.map((p) => p.recipeId), containsAll(['r', 'h']));
    final withNewDescription = newDish.copyWith(
      description: 'Podává se s dušenou rýží.',
    );
    expect(
      pairingsFor(withNewDescription, [rice, mustard]).single.recipeId,
      'h',
    );
  });
}
