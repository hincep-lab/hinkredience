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
