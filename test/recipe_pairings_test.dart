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
}
