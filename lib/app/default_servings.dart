import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/kitchen_math.dart' show YieldUnit;
import '../data/recipe.dart';
import 'providers.dart';

/// Kolik porcí se v domácnosti obvykle vaří (jedno vaření = tři jídla).
const familyServings = 6;

/// Výchozí počet porcí, se kterým se recept otevře (Nastavení → Kuchyně
/// a chutě). Uložený recept se nemění – množství se jen přepočítají.
class DefaultServingsController extends Notifier<int> {
  static const key = 'servings.default';

  @override
  int build() {
    final stored = ref.read(sharedPreferencesProvider).getInt(key);
    return stored == null ? familyServings : stored.clamp(1, 30);
  }

  Future<void> set(int value) async {
    state = value.clamp(1, 30);
    await ref.read(sharedPreferencesProvider).setInt(key, state);
  }
}

final defaultServingsProvider =
    NotifierProvider<DefaultServingsController, int>(
      DefaultServingsController.new,
    );

/// Počet, se kterým se recept zobrazí: u receptů na porce výchozí počet
/// domácnosti, u receptů na kusy, litry či gramy jejich vlastní výnos.
double startServings(Recipe recipe, int preferred) =>
    !recipe.isMarinade &&
        YieldUnit.normalize(recipe.yieldUnit) == YieldUnit.servings
    ? preferred.toDouble()
    : (recipe.servings > 0 ? recipe.servings : 1);
