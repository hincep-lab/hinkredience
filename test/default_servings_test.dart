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
