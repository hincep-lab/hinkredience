import '../data/recipe.dart';
import 'kitchen_math.dart';

/// Na kolik porcí vychází recept, když skutečné množství jedné suroviny
/// je [actual] [actualUnit] (např. maso se zváží až v kuchyni: 730 g místo
/// 800 g). Ostatní suroviny se pak přepočítají ve stejném poměru.
/// Vrací null, když nejde převést (chybí množství, jiná jednotka).
double? servingsForActual({
  required Ingredient ingredient,
  required double recipeServings,
  required double actual,
  String? actualUnit,
}) {
  final planned = ingredient.quantity;
  if (planned == null || planned <= 0 || actual <= 0 || recipeServings <= 0) {
    return null;
  }
  final unit = (actualUnit == null || actualUnit.trim().isEmpty)
      ? ingredient.unit
      : actualUnit.trim();
  final from = toBaseUnit(planned, ingredient.unit);
  final to = toBaseUnit(actual, unit);
  if (foldText(from.unit) != foldText(to.unit)) return null;
  final servings = recipeServings * to.quantity / from.quantity;
  return (servings * 100).round() / 100;
}

/// Poměr suroviny k hlavní surovině: kolik jí patří na 100 g / 100 ml / 1 ks
/// hlavní suroviny. Null, když nejde spočítat.
({double quantity, String unit})? ratioPer(Ingredient item, Ingredient base) {
  if (item.quantity == null || base.quantity == null || base.quantity! <= 0) {
    return null;
  }
  final b = toBaseUnit(base.quantity!, base.unit);
  final perUnit = b.unit == 'g' || b.unit == 'ml' ? 100.0 : 1.0;
  return (quantity: item.quantity! * perUnit / b.quantity, unit: item.unit);
}

/// „na 100 g“, „na 100 ml“, „na 1 ks“ podle jednotky hlavní suroviny.
String ratioBaseLabel(Ingredient base) {
  final b = toBaseUnit(base.quantity ?? 1, base.unit);
  if (b.unit == 'g') return 'na 100 g';
  if (b.unit == 'ml') return 'na 100 ml';
  return 'na 1 ${base.unit.isEmpty ? 'ks' : base.unit}';
}

/// Surovina, podle které se v receptu nejspíš váží (nejtěžší v g/ml).
Ingredient? mainIngredient(Recipe recipe) {
  Ingredient? best;
  var bestQuantity = 0.0;
  for (final item in recipe.ingredients) {
    if (item.quantity == null) continue;
    final base = toBaseUnit(item.quantity!, item.unit);
    if (base.unit != 'g' && base.unit != 'ml') continue;
    if (base.quantity > bestQuantity) {
      best = item;
      bestQuantity = base.quantity;
    }
  }
  return best;
}

/// Suroviny, které patří ke kroku: uložené přiřazení (pořadí + název),
/// a když chybí, odhad z textu kroku ([ingredientsInStep]).
List<Ingredient> stepIngredients(RecipeStep step, List<Ingredient> all) {
  final refs = step.ingredientRefs;
  if (refs == null) return ingredientsInStep(step, all);
  return resolveIngredientRefs(refs, all);
}

/// Uložené odkazy → suroviny. Když se pořadí surovin změnilo, najde se
/// surovina podle názvu; odkaz na smazanou surovinu se vynechá.
List<Ingredient> resolveIngredientRefs(
  List<StepIngredientRef> refs,
  List<Ingredient> all,
) {
  final used = <int>{};
  final out = <Ingredient>[];
  for (final ref in refs) {
    final name = foldText(ref.name.trim());
    var index = -1;
    if (ref.index >= 0 &&
        ref.index < all.length &&
        !used.contains(ref.index) &&
        (name.isEmpty || foldText(all[ref.index].name.trim()) == name)) {
      index = ref.index;
    } else if (name.isNotEmpty) {
      for (var i = 0; i < all.length; i++) {
        if (!used.contains(i) && foldText(all[i].name.trim()) == name) {
          index = i;
          break;
        }
      }
    }
    if (index < 0) continue;
    used.add(index);
    out.add(all[index]);
  }
  return out;
}

/// Suroviny (v pořadí seznamu) → odkazy pro uložení.
List<StepIngredientRef> ingredientRefsFor(
  Iterable<Ingredient> chosen,
  List<Ingredient> all,
) {
  final ids = {for (final item in chosen) item.id};
  return [
    for (var i = 0; i < all.length; i++)
      if (ids.contains(all[i].id))
        StepIngredientRef(index: i, name: all[i].name.trim()),
  ];
}

/// Suroviny zmíněné v textu kroku (podle kmene slova, aby to fungovalo
/// i se skloňováním: „cibuli“ ↔ „Cibule“, „smetanou“ ↔ „Smetana 31 %“).
List<Ingredient> ingredientsInStep(RecipeStep step, List<Ingredient> all) {
  final keys = _words(step.instruction).map(_stem).toSet();
  if (keys.contains('zloutek') || keys.contains('bilek')) keys.add('vejce');
  return [
    for (final item in all)
      if (_stems(item.name).any(keys.contains)) item,
  ];
}

Iterable<String> _words(String text) =>
    RegExp(r'[a-z]+').allMatches(foldText(text)).map((m) => m[0]!);

final _forms = <String, RegExp>{
  'sul': RegExp(r'^(sul|sol(i|i?m|emi)?)$'),
  'cukr': RegExp(r'^cukr(u|em|y|ech|um)?$'),
  'mleko': RegExp(r'^mlek(o|a|u|em)$'),
  'maslo': RegExp(r'^masl(o|a|u|em)$'),
  'vejce': RegExp(r'^(vejc(e|i|em|im|ich)?|vajec|vajick(a|o|em|u|y))$'),
  'zloutek': RegExp(r'^(zloutek|zloutk(y|u|em|um|ach)?)$'),
  'bilek': RegExp(r'^(bilek|bilk(y|u|em|um|ach)?)$'),
  'olej': RegExp(r'^(olej(e|i|em)?|naolejovan[a-z]*)$'),
};

const _skip = {
  'hladka',
  'hruba',
  'polohruba',
  'cerstvy',
  'cerstva',
  'mleta',
  'mlety',
  'sladka',
  'cervena',
  'zelena',
  'bila',
  'cerny',
  'novy',
  'nove',
  'kurecich',
  'kureci',
  'hovezi',
  'veprove',
  'vepr',
  'stehna',
  'kosti',
  'podle',
  'chuti',
};

Set<String> _stems(String name) {
  final words = _words(name).where((w) => w.length >= 4 || w == 'sul');
  final specific = words.where((w) => !_skip.contains(w));
  return (specific.isEmpty ? words : specific).map(_stem).toSet();
}

String _stem(String word) {
  for (final form in _forms.entries) {
    if (form.value.hasMatch(word)) return form.key;
  }
  return word.length < 4 ? word : word.substring(0, word.length >= 6 ? 5 : 4);
}

typedef CookingGroup = ({String? title, List<Ingredient> items, String text});

List<CookingGroup> cookingGroups(RecipeStep step, List<Ingredient> all) {
  if (step.ingredientRefs?.isEmpty == true) return [];
  final assigned = resolveIngredientRefs(step.ingredientRefs ?? [], all);
  final inferred = ingredientsInStep(step, all);
  final used = [
    ...assigned,
    for (final item in inferred)
      if (!assigned.any((a) => foldText(a.name) == foldText(item.name))) item,
  ];
  final text = step.instruction;
  final bowl = RegExp(r'\b(?:v|ve|do) (?:druhe|jine|dalsi) mis(?:e|ce|y|ky)\b')
      .firstMatch(foldText(text));
  if (bowl != null) {
    final first = text.substring(0, bowl.start);
    final second = text.substring(bowl.start);
    List<Ingredient> mentioned(String part) =>
        ingredientsInStep(RecipeStep(id: step.id, instruction: part), used);
    final left = mentioned(first);
    final right = mentioned(second);
    if (!left.any(right.contains) &&
        left.length + right.length == used.length) {
      final leftTitle = _bowlTitle(left);
      final rightTitle = _bowlTitle(right);
      if (leftTitle != null && rightTitle != null && leftTitle != rightTitle) {
        return [
          (title: leftTitle, items: left, text: first),
          (title: rightTitle, items: right, text: second),
        ];
      }
    }
  }
  return [(title: null, items: used, text: text)];
}

String? _bowlTitle(List<Ingredient> items) {
  const wet = {
    'vejce',
    'mleko',
    'maslo',
    'olej',
    'bilek',
    'zloutek',
    'voda',
    'smeta',
  };
  const dry = {'mouk', 'cukr', 'sul', 'prase', 'kakao', 'skrob'};
  final keys = items.map((i) => _stems(i.name));
  if (keys.any((words) => words.any(wet.contains))) return 'Mokrá část';
  if (items.isNotEmpty && keys.every((words) => words.any(dry.contains))) {
    return 'Suchá část';
  }
  return null;
}

String cookingIngredientLabel(
  Ingredient item,
  String instruction,
  double fromServings,
  double toServings,
) {
  if (_stems(item.name).contains('vejce')) {
    final keys = _words(instruction).map(_stem).toSet();
    final parts = [
      if (keys.contains('zloutek')) 'žloutky',
      if (keys.contains('bilek')) 'bílky',
    ];
    if (parts.isNotEmpty) {
      return [
        'Vejce',
        item.amountLabel(
          fromServings: fromServings,
          toServings: toServings,
          separatedEggs: true,
        ),
        '${parts.join(' a ')} z těchto vajec',
      ].where((s) => s.isNotEmpty).join(' · ');
    }
  }
  return [
    item.nameLabel(fromServings: fromServings, toServings: toServings),
    item.amountLabel(fromServings: fromServings, toServings: toServings),
  ].where((s) => s.isNotEmpty).join(' · ');
}
