import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/formatters.dart';
import '../../core/material.dart';
import '../../core/recipe_groups.dart';
import '../../core/widgets.dart';
import '../home/home_widgets.dart'
    show GroupGrid, RecipePhotoCard, RecipeListRow;
import '../sync/sync_status.dart';
import '../../data/recipe.dart';
import 'marinade_picker_sheet.dart';

// Stejná volba v receptech i oblíbených, pouze v tomto zařízení.
final _layoutProvider = NotifierProvider<_RecipeLayout, bool>(
  _RecipeLayout.new,
);

class _RecipeLayout extends Notifier<bool> {
  static const _key = 'recipes.grid.v1';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<void> toggle() async {
    state = !state;
    await ref.read(sharedPreferencesProvider).setBool(_key, state);
  }
}

enum RecipeFilter { categories, all, favorites, newest }

/// Ikona kategorie pro dlaždice bez fotografie.
IconData categoryIcon(String category) {
  for (final g in recipeGroups) {
    if (g.label == category) return g.icon;
  }
  return _legacyCategoryIcon(category);
}

IconData _legacyCategoryIcon(String category) => switch (category) {
  'Maso' => Icons.kebab_dining_rounded,
  'Drůbež' => Icons.egg_alt_rounded,
  'Ryby' => Icons.set_meal_rounded,
  'Polévky' => Icons.soup_kitchen_rounded,
  'Omáčky' => Icons.water_drop_rounded,
  'Přílohy' => Icons.rice_bowl_rounded,
  'Pečení' => Icons.bakery_dining_rounded,
  'Dezerty' => Icons.cake_rounded,
  'Těsta' => Icons.breakfast_dining_rounded,
  'Pizza' => Icons.local_pizza_rounded,
  'Gril' => Icons.outdoor_grill_rounded,
  'Zavařování' => Icons.kitchen_rounded,
  _ => Icons.restaurant_rounded,
};

/// Vyfiltruje a seřadí recepty podle zvoleného pohledu.
List<Recipe> filterRecipes(
  List<Recipe> recipes, {
  required RecipeFilter filter,
  String query = '',
  String? category,
  String? group,
  String? tag,
}) {
  final result = [
    for (final recipe in recipes)
      if ((filter != RecipeFilter.favorites || recipe.isFavorite) &&
          (category == null || recipe.category == category) &&
          (group == null || groupIdsOf(recipe).contains(group)) &&
          (tag == null || hasTag(recipe, tag)) &&
          recipe.matches(query))
        recipe,
  ];
  if (filter == RecipeFilter.newest) {
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  } else {
    result.sort(
      (a, b) => foldForSearch(a.title).compareTo(foldForSearch(b.title)),
    );
  }
  return result;
}

class RecipesScreen extends ConsumerStatefulWidget {
  const RecipesScreen({
    super.key,
    this.initialQuery = '',
    this.initialCategory,
    this.initialGroup,
    this.initialTag,
    this.favoritesOnly = false,
  });

  final String initialQuery;
  final String? initialCategory;

  /// Skupina z domovské obrazovky (Hovězí maso, Polévky…).
  final String? initialGroup;

  /// Štítek ze záložky Štítky.
  final String? initialTag;

  /// Záložka „Oblíbené“ – stejný seznam, jen bez přepínání pohledů.
  final bool favoritesOnly;

  @override
  ConsumerState<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends ConsumerState<RecipesScreen> {
  late final _search = TextEditingController(text: widget.initialQuery);
  late RecipeFilter _filter = widget.favoritesOnly
      ? RecipeFilter.favorites
      : RecipeFilter.categories;
  late String? _category = widget.initialCategory;
  late String? _group = widget.initialGroup;
  late String? _tag = widget.initialTag;

  /// Předchozí výběry (skupina, kategorie, štítek, pohled) pro tlačítko
  /// Zpět: vrací o krok, ne ven z aplikace.
  final _history = <_FilterState>[];

  _FilterState get _current =>
      (filter: _filter, category: _category, group: _group, tag: _tag);

  bool get _hasFilter => _group != null || _category != null || _tag != null;

  /// Změna výběru uživatelem: uloží předchozí stav pro krok zpět. Na webu
  /// se výběr propíše do adresy, takže funguje i Zpět v prohlížeči.
  void _change(VoidCallback update) {
    final before = _current;
    setState(update);
    if (_current == before) return;
    if (kIsWeb && !widget.favoritesOnly) {
      context.go(
        Routes.recipesWith(category: _category, group: _group, tag: _tag),
      );
    } else {
      _history.add(before);
    }
  }

  /// Zpět: nejdřív zruší hledání, pak vrátí předchozí výběr.
  void _stepBack() {
    if (_query.isNotEmpty) {
      setState(_search.clear);
      FocusScope.of(context).unfocus();
      return;
    }
    if (_history.isNotEmpty) {
      final previous = _history.removeLast();
      setState(() {
        _filter = previous.filter;
        _category = previous.category;
        _group = previous.group;
        _tag = previous.tag;
      });
      return;
    }
    if (_hasFilter) {
      setState(() {
        _category = null;
        _group = null;
        _tag = null;
      });
    }
  }

  bool get _canLeave => _query.isEmpty && _history.isEmpty && !_hasFilter;

  @override
  void didUpdateWidget(RecipesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Web: adresa je zdroj pravdy (Zpět v prohlížeči ji vrátí).
    if (kIsWeb && !widget.favoritesOnly) {
      if (widget.initialCategory != oldWidget.initialCategory ||
          widget.initialGroup != oldWidget.initialGroup ||
          widget.initialTag != oldWidget.initialTag) {
        _category = widget.initialCategory;
        _group = widget.initialGroup;
        _tag = widget.initialTag;
        if (_group != null) _filter = RecipeFilter.categories;
      }
    }
    // Hledání spuštěné z hlavní obrazovky.
    if (widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery.isNotEmpty) {
      _search.text = widget.initialQuery;
    }
    if (widget.initialCategory != oldWidget.initialCategory &&
        widget.initialCategory != null) {
      _category = widget.initialCategory;
    }
    if (widget.initialGroup != oldWidget.initialGroup &&
        widget.initialGroup != null) {
      _group = widget.initialGroup;
      _filter = RecipeFilter.categories;
    }
    if (widget.initialTag != oldWidget.initialTag &&
        widget.initialTag != null) {
      _tag = widget.initialTag;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String get _query => _search.text.trim();

  bool get _showCategoryGrid =>
      !widget.favoritesOnly &&
      _filter == RecipeFilter.categories &&
      _category == null &&
      _group == null &&
      _tag == null &&
      _query.isEmpty;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _canLeave,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _stepBack();
    },
    child: _buildScreen(context),
  );

  Widget _buildScreen(BuildContext context) {
    final recipes = ref.watch(recipesProvider);

    final grid = ref.watch(_layoutProvider);
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text(
          widget.favoritesOnly ? 'Oblíbené' : 'Recepty',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (!_showCategoryGrid)
            IconButton(
              tooltip: grid ? 'Zobrazit seznam' : 'Zobrazit mřížku',
              icon: Icon(
                grid ? Icons.view_list_rounded : Icons.grid_view_rounded,
              ),
              onPressed: ref.read(_layoutProvider.notifier).toggle,
            ),
          const SyncStatusButton(),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              tooltip: 'Nový recept',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.copper,
                foregroundColor: AppColors.onAccent,
              ),
              onPressed: () => context.push(Routes.newRecipeIn(_category)),
              icon: const Icon(Icons.add_rounded, size: 25),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Hledat recept nebo surovinu',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.textSecondary,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Vymazat hledání',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
          ),
          if (!widget.favoritesOnly)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final (filter, label) in const [
                    (RecipeFilter.categories, 'Kategorie'),
                    (RecipeFilter.favorites, 'Oblíbené'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: _filter == filter,
                        showCheckmark: false,
                        onSelected: (_) => _change(() {
                          _filter = filter;
                          if (filter == RecipeFilter.categories) {
                            _category = null;
                            _group = null;
                          }
                        }),
                      ),
                    ),
                  // Štítky (dříve samostatná záložka): výběr podle
                  // příležitosti, kuchyně a způsobu přípravy.
                  ActionChip(
                    avatar: const Icon(
                      Icons.sell_outlined,
                      size: 18,
                      color: AppColors.copperGold,
                    ),
                    label: const Text('Štítky'),
                    onPressed: () => context.push(Routes.tags),
                  ),
                  const SizedBox(width: 8),
                  for (final (filter, label) in const [
                    (RecipeFilter.all, 'Vše'),
                    (RecipeFilter.newest, 'Nové'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: _filter == filter,
                        showCheckmark: false,
                        onSelected: (_) => _change(() {
                          _filter = filter;
                          if (filter == RecipeFilter.categories) {
                            _category = null;
                            _group = null;
                          }
                        }),
                      ),
                    ),
                ],
              ),
            ),
          if (_group != null || _tag != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  children: [
                    if (_group != null)
                      InputChip(
                        avatar: Icon(
                          recipeGroupById(_group!).icon,
                          size: 18,
                          color: AppColors.copperGold,
                        ),
                        label: Text(recipeGroupById(_group!).label),
                        onDeleted: () => _change(() => _group = null),
                        deleteButtonTooltipMessage: 'Zrušit skupinu',
                      ),
                    if (_tag != null)
                      InputChip(
                        avatar: const Icon(
                          Icons.sell_outlined,
                          size: 18,
                          color: AppColors.copperGold,
                        ),
                        label: Text(_tag!),
                        onDeleted: () => _change(() => _tag = null),
                        deleteButtonTooltipMessage: 'Zrušit štítek',
                      ),
                  ],
                ),
              ),
            ),
          if (_category != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  avatar: Icon(
                    categoryIcon(_category!),
                    size: 18,
                    color: AppColors.copperGold,
                  ),
                  label: Text(_category!),
                  onDeleted: () => _change(() => _category = null),
                  deleteButtonTooltipMessage: 'Zrušit kategorii',
                ),
              ),
            ),
          if (_group == 'marinady' || _category == 'Marinády')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const Key('marinade-folder-picker'),
                  onPressed: recipes.value == null
                      ? null
                      : () async {
                          final recipeId = await showMarinadePickerSheet(
                            context,
                            recipes.value!,
                          );
                          if (context.mounted && recipeId != null) {
                            context.push(Routes.recipe(recipeId));
                          }
                        },
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Hodí se k'),
                ),
              ),
            ),
          Expanded(
            child: recipes.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => ErrorState(
                error: error,
                onRetry: () => ref.invalidate(recipeRepositoryProvider),
              ),
              data: (all) {
                if (_showCategoryGrid) {
                  return ListView(
                    padding: const EdgeInsets.only(top: 8, bottom: 96),
                    children: [
                      _ApplianceFolders(
                        recipes: all,
                        onSelected: (group) => _change(() => _group = group.id),
                      ),
                      GroupGrid(
                        recipes: all,
                        onSelected: (group) => _change(() => _group = group.id),
                      ),
                    ],
                  );
                }
                final visible = filterRecipes(
                  all,
                  filter: _filter,
                  query: _query,
                  category: _category,
                  group: _group,
                  tag: _tag,
                );
                if (visible.isEmpty) return _empty(all.isEmpty);
                if (!grid) {
                  return ListView.separated(
                    key: const PageStorageKey('recipes-list'),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                    itemCount: visible.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        RecipeListRow(recipe: visible[index]),
                  );
                }
                // Karty s dominantní fotkou, na telefonu dvě vedle sebe.
                return GridView.builder(
                  key: const PageStorageKey('recipes-grid'),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 260,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio:
                        0.74 /
                        MediaQuery.textScalerOf(context)
                            .scale(1)
                            .clamp(1.0, 2.0),
                  ),
                  itemCount: visible.length,
                  itemBuilder: (context, index) =>
                      RecipePhotoCard(recipe: visible[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(bool cookbookEmpty) {
    if (_query.isNotEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'Nic jsme nenašli',
        message: 'Pro „$_query“ není v kuchařce žádný recept.',
      );
    }
    if (_filter == RecipeFilter.favorites && !cookbookEmpty) {
      return const EmptyState(
        icon: Icons.favorite_outline_rounded,
        title: 'Zatím žádné oblíbené',
        message: 'Recept přidáte mezi oblíbené srdíčkem v jeho detailu.',
      );
    }
    for (final group in applianceGroups) {
      if (_group == group.id) {
        return EmptyState(
          icon: group.icon,
          title: 'Tady zatím nic není',
          message:
              'V úpravě receptu přidej štítek „${group.label}“. '
              'Recept zůstane i ve své kategorii.',
          actionLabel: 'Zpět na kategorie',
          onAction: () => _change(() => _group = null),
        );
      }
    }
    return EmptyState(
      icon: Icons.menu_book_rounded,
      title: _category == null ? 'Kuchařka je prázdná' : 'Tady zatím nic není',
      message: _category == null
          ? 'Přidejte svůj první recept.'
          : 'V kategorii $_category zatím není žádný recept.',
      actionLabel: 'Nový recept',
      onAction: () => context.push(Routes.newRecipeIn(_category)),
    );
  }
}

typedef _FilterState = ({
  RecipeFilter filter,
  String? category,
  String? group,
  String? tag,
});

class _ApplianceFolders extends StatelessWidget {
  const _ApplianceFolders({required this.recipes, required this.onSelected});

  final List<Recipe> recipes;
  final ValueChanged<RecipeGroup> onSelected;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{for (final g in applianceGroups) g.id: 0};
    for (final recipe in recipes) {
      if (recipe.isDeleted) continue;
      for (final id in applianceGroupIdsOf(recipe)) {
        counts[id] = counts[id]! + 1;
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Podle spotřebiče',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final scaled = MediaQuery.textScalerOf(context).scale(14);
              final columns = constraints.maxWidth >= 260 && scaled <= 20
                  ? 2
                  : 1;
              final width =
                  (constraints.maxWidth - 8 * (columns - 1)) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final group in applianceGroups)
                    SizedBox(
                      width: width,
                      child: HkCard(
                        key: Key('appliance-folder-${group.id}'),
                        padding: const EdgeInsets.all(10),
                        onTap: () => onSelected(group),
                        child: Row(
                          children: [
                            Icon(
                              group.icon,
                              color: AppColors.copperGold,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    group.label,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge,
                                  ),
                                  Text(
                                    receptyCount(counts[group.id]!),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
