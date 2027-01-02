import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/default_servings.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  test('Recepty na porce se otevřou na 6 porcí, kusy podle receptu', () {
    expect(familyServings, 6);
    expect(startServings(sampleRecipe(), 6), 6);
    final pieces = sampleRecipe().copyWith(servings: 12, yieldUnit: 'ks');
    expect(startServings(pieces, 6), 12);
  });

  test('Marinády respektují hmotnost masa, nikoli výchozích 6 porcí', () {
    final recipe = sampleRecipe(category: 'Marinády')
        .copyWith(servings: 1, description: 'Na 1 kg kuřecího masa.');
    expect(startServings(recipe, 6), 1);
    expect(recipe.marinadeBaseKg, 1);
    expect(recipe.amountLabel(startServings(recipe, 6)), '1 kg masa');
    expect(recipe.internalAmount(1.6), 1.6);
    expect(recipe.amountLabel(recipe.internalAmount(1.625)), '1,625 kg masa');
    final legacy = recipe.copyWith(servings: 6, description: 'Na 750 g masa.');
    expect(startServings(legacy, 4), 6);
    expect(legacy.internalAmount(1.5), 12);
    expect(legacy.marinadeBaseKg, 0.75);
    expect(
      legacy.copyWith(description: 'Na 450–500 g masa.').marinadeBaseKg,
      0.5,
    );
    expect(
      legacy.copyWith(description: 'Směs do skleničky.').amountLabel(6),
      '1 dávka',
    );
    expect(
      legacy.copyWith(altYield: 1.6, altYieldUnit: 'kg').marinadeBaseKg,
      1.6,
    );
    expect(
      legacy.copyWith(altYield: 1600.0, altYieldUnit: 'g').marinadeBaseKg,
      1.6,
    );
    expect(recipe.scaledStep('Vpichuj po 5–10 ml.', 2), 'Vpichuj po 5–10 ml.');
  });

  test('Výchozí počet porcí se uloží a přečte', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    expect(container.read(defaultServingsProvider), 6);
    await container.read(defaultServingsProvider.notifier).set(8);
    expect(container.read(defaultServingsProvider), 8);
    expect(prefs.getInt(DefaultServingsController.key), 8);
  });
}
