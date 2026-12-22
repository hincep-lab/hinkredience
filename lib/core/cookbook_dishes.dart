/// Vlastní recepty z kuchařky jako jídla do jídelníčku z akcí: recept se
/// nabídne, když je v jednom obchodě v akci jeho hlavní surovina. Kus masa
/// musí sedět („hovězí líčka“ nejsou „hovězí zadní“).
library;

import '../data/recipe.dart';
import 'best_buy.dart' show PriceOffer, productMatches;
import 'kitchen_math.dart' show YieldUnit, foldText, toBaseUnit;
import 'pantry.dart' show pantryHas, pantryStaples;
import 'recipe_groups.dart' as groups show groupOf;
import 'sale_dishes.dart';
import 'sale_recipes.dart' show usableOffers;

/// Skupiny receptů, které jsou samy o sobě oběd nebo večeře.
const _mainCourses = {
  'hovezi',
  'veprove',
  'drubez',
  'ryby',
  'testoviny',
  'bezmasa',
};

/// Maso z letáků – podle něj se hlídá pestrost týdne.
const _meats = {'kure', 'veprove', 'hovezi', 'mlete'};

/// U masových receptů musí být hlavní surovinou maso, ne příloha.
const _meatCourses = {'hovezi', 'veprove', 'drubez'};
const _meatMains = {..._meats, 'klobasa'};

/// Odhad váhy kusu masa (stehno, kotleta), když recept píše kusy.
const _pieceGrams = 250.0;

/// Základ, u kterého nezáleží na druhu: stačí stejná skupina.
const _basics = {
  'maslo',
  'mleko',
  'vejce',
  'brambory',
  'cibule',
  'mrkev',
  'zampiony',
  'smetana',
  'zakysana',
};

/// Sušené a hotové suroviny nejsou čerstvé zboží z letáku.
const _dry = ['susen', 'prasek', 'prasku', 'vyvar', 'koreni', 'skrob'];

bool _isFish(String name) => const [
  'losos',
  'tresk',
  'pstruh',
  'kapr',
  'candat',
  'tunak',
  'makrel',
  'ryb',
].any(foldText(name).contains);

bool _isStaple(String name) => pantryStaples.any((s) => pantryHas(s, name));

/// Skupina z letáků; „mletý“ jen u masa (ne muškátový oříšek ani zázvor).
String? _groupOf(String name) {
  final folded = foldText(name);
  if (_dry.any(folded.contains)) return null;
  final group = groupOf(name);
  if (group == 'mlete' &&
      !const ['mas', 'hovez', 'vepr', 'kurec', 'krut'].any(folded.contains)) {
    return null;
  }
  return group;
}

/// Možnosti v názvu: „Kuřecí stehna nebo prsa“ → „Kuřecí stehna“, „Kuřecí
/// prsa“. Závorky se vynechají.
List<String> ingredientOptions(String name) {
  final plain = name.replaceAll(RegExp(r'\([^)]*\)'), ' ').trim();
  final parts = [
    for (final p in plain.split(RegExp(r'\s+nebo\s+|\s*/\s*|\s*,\s*')))
      if (p.trim().isNotEmpty) p.trim(),
  ];
  if (parts.isEmpty) return [name];
  final animal = parts.first.split(RegExp(r'\s+')).first;
  final isMeat = _meats.contains(_groupOf(parts.first));
  return [
    for (final (i, p) in parts.indexed)
      i > 0 && isMeat && _groupOf(p) == null ? '$animal $p' : p,
  ];
}

bool _matches(String ingredient, String? group, PriceOffer offer) {
  if (group != _groupOf(offer.product)) return false;
  if (_basics.contains(group)) return true;
  return ingredientOptions(ingredient)
      .any((option) => productMatches(option, offer.product));
}

class _CookbookDish {
  const _CookbookDish(this.dish, this.names);

  final Dish dish;

  /// Klíč suroviny → její název a skupina z letáků.
  final Map<String, ({String name, String? group})> names;
}

/// Recept jako jídlo (množství přepočtená na [Dish.servings] porcí), nebo
/// null, když to není hlavní jídlo na porce.
_CookbookDish? _toDish(Recipe r) {
  if (r.deletedAt != null || r.servings <= 0) return null;
  if (YieldUnit.normalize(r.yieldUnit) != YieldUnit.servings) return null;
  final course = groups.groupOf(r).id;
  if (!_mainCourses.contains(course)) return null;
  final factor = Dish.servings / r.servings;
  final names = <String, ({String name, String? group})>{};
  final ingredients = <DishIngredient>[];
  String? main;
  var mainWeight = 0.0;
  var mainIsMeat = false;
  for (final (index, i) in r.ingredients.indexed) {
    final name = i.name.trim();
    if (name.isEmpty) continue;
    final quantity = i.quantity == null ? null : i.quantity! * factor;
    final group = _isStaple(name) ? null : _groupOf(name);
    // Ceny se hledají jen u hlídaných skupin (maso, mléčné, brambory…) a
    // u ryby; u ostatního by shoda názvu z letáku nebyla spolehlivá.
    // Stejná skupina podruhé (máslo do těsta i na pánev) se nepočítá.
    final fish = group == null && course == 'ryby' && _isFish(name);
    final key = fish
        ? 'ryba-$index'
        : (group == null || names.containsKey(group) ? null : group);
    ingredients.add(DishIngredient(name, quantity, i.unit, key));
    if (key == null) continue;
    names[key] = (name: name, group: group);
    if (i.quantity == null) continue;
    final base = toBaseUnit(i.quantity!, i.unit);
    final meat = fish || _meatMains.contains(group);
    final double weight;
    if (base.unit == 'g') {
      weight = base.quantity;
    } else if (meat && foldText(base.unit).startsWith('k')) {
      weight = base.quantity * _pieceGrams;
    } else {
      continue;
    }
    if ((meat && !mainIsMeat) || (meat == mainIsMeat && weight > mainWeight)) {
      main = key;
      mainWeight = weight;
      mainIsMeat = meat;
    }
  }
  if (main == null) return null;
  if ((_meatCourses.contains(course) || course == 'ryby') && !mainIsMeat) {
    return null;
  }
  return _CookbookDish(
    Dish(
      id: 'recept-${r.id}',
      recipeId: r.id,
      title: r.title,
      description: r.description,
      category: r.category,
      minutes: r.effectiveTotalMinutes,
      main: [main],
      ingredients: ingredients,
      steps: [for (final s in r.steps) s.instruction],
    ),
    names,
  );
}

/// Recepty z kuchařky, jejichž hlavní surovina je v některém obchodě
/// v akci. Akce se berou vždy jen z jednoho obchodu.
List<DishOnSale> cookbookDishesFromSales(
  List<Recipe> recipes,
  List<PriceOffer> offers,
  DateTime today,
) {
  final byChain = <String, List<PriceOffer>>{};
  for (final o in usableOffers(offers, today)) {
    (byChain[o.chain] ??= []).add(o);
  }
  if (byChain.isEmpty) return const [];
  final out = <DishOnSale>[];
  for (final recipe in recipes) {
    final entry = _toDish(recipe);
    if (entry == null) continue;
    for (final MapEntry(key: chain, value: chainOffers) in byChain.entries) {
      PriceOffer? best(String key) {
        final item = entry.names[key]!;
        PriceOffer? found;
        for (final o in chainOffers) {
          if (found != null && o.price >= found.price) continue;
          if (_matches(item.name, item.group, o)) found = o;
        }
        return found;
      }

      if (best(entry.dish.main.first) == null) continue;
      out.add(
        DishOnSale(entry.dish, {
          for (final key in entry.names.keys)
            if (best(key) case final offer?) key: offer,
        }, chain: chain),
      );
    }
  }
  return out..sort(compareDishes);
}

/// Nejlepší akce pro každý recept (id receptu → jídlo v akci).
Map<String, DishOnSale> bestDeals(List<DishOnSale> dishes) {
  final out = <String, DishOnSale>{};
  for (final d in [...dishes]..sort(compareDishes)) {
    final id = d.dish.recipeId;
    if (id != null) out.putIfAbsent(id, () => d);
  }
  return out;
}
