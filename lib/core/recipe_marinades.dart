import '../data/recipe.dart';
import 'kitchen_math.dart' show foldText;

final _schnitzel = RegExp(r'\b(rizek|rizky|rizecky)\b');

/// Match the intended use of a standalone marinade, not a main dish
/// that only happens to contain one.
Recipe? schnitzelMarinadeFor(Recipe dish, Iterable<Recipe> catalog) {
  final category = foldText(dish.category);
  final title = foldText(dish.title);
  if (dish.isDeleted ||
      category == 'marinady' ||
      !_schnitzel.hasMatch(title) ||
      RegExp(r'\b(holandsk\w*|ryb\w*|celer\w*|zelenin\w*|houb\w*|sojov\w*)\b')
          .hasMatch(title) ||
      RegExp(r'bezmas|vegetar|vegan|ryby').hasMatch(category)) {
    return null;
  }
  final candidates =
      catalog.where((recipe) {
        if (recipe.id == dish.id ||
            recipe.isDeleted ||
            foldText(recipe.category) != 'marinady') {
          return false;
        }
        return recipe.tags.any((tag) => foldText(tag) == 'na rizky') ||
            foldText(recipe.title).contains('marinada na rizky');
      }).toList()..sort((a, b) {
        final favorite = (b.isFavorite ? 1 : 0).compareTo(a.isFavorite ? 1 : 0);
        if (favorite != 0) return favorite;
        final order = foldText(a.title).compareTo(foldText(b.title));
        return order == 0 ? a.id.compareTo(b.id) : order;
      });
  return candidates.firstOrNull;
}

bool isMarinade(Recipe recipe) =>
    !recipe.isDeleted && foldText(recipe.category) == 'marinady';

List<String> marinadeMeats(Recipe recipe) => _useTags(recipe, 'maso');
List<String> marinadeMethods(Recipe recipe) => _useTags(recipe, 'uprava');

List<String> _useTags(Recipe recipe, String prefix) {
  final values = <String, String>{};
  for (final tag in recipe.tags) {
    final colon = tag.indexOf(':');
    if (colon < 0 || foldText(tag.substring(0, colon).trim()) != prefix) {
      continue;
    }
    final value = tag.substring(colon + 1).trim();
    if (value.isNotEmpty) values.putIfAbsent(foldText(value), () => value);
  }
  return values.values.toList(growable: false);
}

List<String> marinadeChoices(
  Iterable<Recipe> recipes,
  List<String> Function(Recipe) tags,
) {
  final values = <String, String>{};
  for (final recipe in recipes.where(isMarinade)) {
    for (final value in tags(recipe)) {
      values.putIfAbsent(foldText(value), () => value);
    }
  }
  return values.values.toList()
    ..sort((a, b) => foldText(a).compareTo(foldText(b)));
}

List<Recipe> selectMarinades(
  Iterable<Recipe> recipes, {
  String? meat,
  String? method,
}) {
  bool matches(List<String> labels, String? chosen) =>
      chosen == null ||
      labels.any((label) => foldText(label) == foldText(chosen));
  return [
    for (final recipe in recipes)
      if (isMarinade(recipe) &&
          matches(marinadeMeats(recipe), meat) &&
          matches(marinadeMethods(recipe), method))
        recipe,
  ]..sort((a, b) {
    final favorite = (b.isFavorite ? 1 : 0).compareTo(a.isFavorite ? 1 : 0);
    if (favorite != 0) return favorite;
    return foldText(a.title).compareTo(foldText(b.title));
  });
}
