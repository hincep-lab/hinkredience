import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/recipe_marinades.dart';
import 'package:hinkredience/core/recipe_pairings.dart';

import 'support.dart';

void main() {
  test(
    'řízky odkazují na uloženou aktivní marinádu, nikoli na hotové jídlo',
    () {
      final marinade = sampleRecipe(
        id: 'm',
        category: 'Marinády',
        title: 'Smetanová marináda na řízky',
      );
      final wholeDish = sampleRecipe(
        id: 'w',
        category: 'Drůbež',
        title: 'Marináda na řízky',
      );
      final other = sampleRecipe(
        id: 'x',
        category: 'Marinády',
        title: 'Marináda na tofu',
      );
      final removed = marinade.copyWith(deletedAt: DateTime.utc(2026));
      for (final name in [
        'Vepřový řízek',
        'Kuřecí řízky',
        'Řízečky z krkovice',
      ]) {
        final dish = sampleRecipe(id: 'dish', title: name);
        expect(schnitzelMarinadeFor(dish, [wholeDish, removed, other]), isNull);
        expect(
          schnitzelMarinadeFor(dish, [wholeDish, other, marinade])?.id,
          'm',
        );
      }
      expect(pairingsFor(marinade, [wholeDish]), isEmpty);
      for (final name in [
        'Holandský řízek',
        'Celerový řízek',
        'Rybí řízečky',
        'Losos',
      ]) {
        expect(
          schnitzelMarinadeFor(sampleRecipe(id: 'dish', title: name), [
            marinade,
          ]),
          isNull,
        );
      }
    },
  );
}
