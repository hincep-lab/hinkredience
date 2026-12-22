import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/kitchen_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/app_update.dart';
import '../../core/material.dart';
import '../../core/personalization.dart';
import '../../core/recipe_groups.dart';
import '../../core/widgets.dart';
import '../../data/recipe.dart';
import '../hinkulin/hinkulin_logic.dart';
import '../hinkulin/hinkulin_widgets.dart';
import '../kitchen/sale_plan.dart' show chainName;
import '../kitchen/serving_time.dart';
import '../sync/sync_status.dart';
import 'home_editorial.dart';
import 'home_widgets.dart';

part 'home_parts/header_hero.dart';
part 'home_parts/filters.dart';
part 'home_parts/sections.dart';

/// Doporučené recepty bez deníku a chutí (oblíbené a hodnocení napřed).
List<Recipe> recommendRecipes(List<Recipe> recipes, {int limit = 6}) => [
  for (final r in recommend(recipes: recipes, limit: limit)) r.recipe,
];

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();
  var _filters = const RecipeFilters();

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Předchozí výběry filtrů: Zpět vrací o krok, ne ven z aplikace.
  final _history = <RecipeFilters>[];

  void _setFilters(RecipeFilters filters) {
    // Psaní do hledání se do historie nezapisuje (Zpět ho smaže celé).
    if (filters.copyWith(query: '').isEmpty) {
      // Vše zrušeno: další Zpět už aplikaci zavře.
      _history.clear();
    } else if (!_sameSelection(filters, _filters)) {
      _history.add(_filters.copyWith(query: ''));
    }
    setState(() => _filters = filters);
  }

  static bool _sameSelection(RecipeFilters a, RecipeFilters b) =>
      setEquals(a.prep, b.prep) &&
      setEquals(a.times, b.times) &&
      setEquals(a.occasions, b.occasions) &&
      setEquals(a.groups, b.groups) &&
      setEquals(a.cuisines, b.cuisines) &&
      setEquals(a.tags, b.tags) &&
      a.withoutPhoto == b.withoutPhoto &&
      a.timeMode == b.timeMode;

  bool get _canLeave => _filters.isEmpty && _history.isEmpty;

  /// Zpět: nejdřív smaže hledaný text, pak vrátí předchozí výběr filtrů.
  void _stepBack() {
    if (_filters.query.trim().isNotEmpty) {
      _search.clear();
      FocusScope.of(context).unfocus();
      setState(() => _filters = _filters.copyWith(query: ''));
      return;
    }
    final previous = _history.isNotEmpty
        ? _history.removeLast()
        : RecipeFilters(timeMode: _filters.timeMode);
    setState(() => _filters = previous);
  }

  void _togglePrep(PrepMethod p) {
    final next = {..._filters.prep};
    if (!next.remove(p)) next.add(p);
    _setFilters(_filters.copyWith(prep: next));
  }

  void _toggleTime(TimeFilter t) {
    final next = {..._filters.times};
    if (!next.remove(t)) next.add(t);
    _setFilters(_filters.copyWith(times: next));
  }

  void _setTimeMode(TimeMode mode) =>
      _setFilters(_filters.copyWith(timeMode: mode));

  void _toggleOccasion(String o) {
    final next = {..._filters.occasions};
    if (!next.remove(o)) next.add(o);
    _setFilters(_filters.copyWith(occasions: next));
  }

  void _toggleCuisine(String c) {
    final next = {..._filters.cuisines};
    if (!next.remove(c)) next.add(c);
    _setFilters(_filters.copyWith(cuisines: next));
  }

  void _toggleTag(String t) {
    final next = {..._filters.tags};
    if (!next.remove(t)) next.add(t);
    _setFilters(_filters.copyWith(tags: next));
  }

  void _toggleGroup(String id) {
    final next = {..._filters.groups};
    if (!next.remove(id)) next.add(id);
    _setFilters(_filters.copyWith(groups: next));
  }

  void _startFromTile(VoidCallback select) {
    // Po kliku níž na stránce ukaž začátek výsledků, ne starou pozici.
    if (_scroll.hasClients) _scroll.jumpTo(0);
    select();
  }

  /// Otevře výběr jedné skupiny filtrů ve spodním panelu.
  Future<void> _openFilters(_FilterSection section, List<String> cuisines) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _FilterSheet(
        section: section,
        cuisines: cuisines,
        read: () => _filters,
        onTogglePrep: _togglePrep,
        onToggleTime: _toggleTime,
        onTimeMode: _setTimeMode,
        onToggleOccasion: _toggleOccasion,
        onToggleCuisine: _toggleCuisine,
      ),
    );
  }

  /// Vymaže všechny filtry i hledaný text.
  void _clearAll() {
    _search.clear();
    FocusScope.of(context).unfocus();
    _setFilters(RecipeFilters(timeMode: _filters.timeMode));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _canLeave,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _stepBack();
    },
    child: _buildHome(context),
  );

  Widget _buildHome(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final recipesAsync = ref.watch(recipesProvider);
    final recipes = [
      for (final r in recipesAsync.value ?? const <Recipe>[])
        if (!r.isDeleted) r,
    ];
    final favorites = [
      for (final r in recipes)
        if (r.isFavorite) r,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final open = ref.watch(openSessionProvider).value;
    final wishCount = (ref.watch(wishesProvider).value ?? const [])
        .where((w) => !w.isPlanned)
        .length;
    final aiBadge = ref.watch(aiEnabledProvider) ? null : 'Vypnuto';
    final results = _filters.isEmpty ? null : _filters.apply(recipes);
    final cuisines = cuisinesIn(recipes);
    final now = DateTime.now();
    final deals = ref.watch(cookbookDealsProvider);
    final featured = results == null
        ? recommendFor(recipes, now, deals: deals)
        : null;
    final picks = results == null
        ? recommend(
            recipes: recipes,
            diary: ref.watch(diaryProvider).value ?? const [],
            profile: ref.watch(tasteProfileProvider),
          )
        : null;
    final cooked = [
      for (final recipe in recipes)
        if (recipe.lastCookedAt != null) recipe,
    ]..sort((a, b) => b.lastCookedAt!.compareTo(a.lastCookedAt!));

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('home-scroll'),
          controller: _scroll,
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            _Header(
              // Nabídka je teď záložka Více.
              onMenu: () => context.go(Routes.more),
              onAlerts: () => context.push(Routes.family),
              alertDot: wishCount > 0,
            ),
            _Hero(
              name: settings.greetingName,
              search: _search,
              focus: _searchFocus,
              onChanged: (value) =>
                  _setFilters(_filters.copyWith(query: value)),
              onClear: () {
                _search.clear();
                _setFilters(_filters.copyWith(query: ''));
              },
            ),
            const SizedBox(height: 14),
            _FilterBar(
              filters: _filters,
              hasCuisines: cuisines.isNotEmpty,
              onOpen: (section) => _openFilters(section, cuisines),
            ),
            if (results != null)
              ..._results(recipes, results)
            else ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    const UpdateCard(),
                    if (open != null && open.recipeId != null)
                      _CookingNow(
                        title: open.recipeTitle,
                        onTap: () => context.push(Routes.cook(open.recipeId!)),
                      ),
                  ],
                ),
              ),
              TodayTable(recipes: recipes),
              if (featured != null) ...[
                const SizedBox(height: 6),
                HomeDishDeck(
                  captions: {
                    for (final e in deals.entries)
                      if (e.value.chain != null)
                        e.key: 'V akci · ${chainName(e.value.chain)}',
                  },
                  recipes: [
                    featured,
                    ...picks!
                        .map((p) => p.recipe)
                        .where((r) => r.id != featured.id)
                        .take(3),
                  ],
                ),
              ],
              if (cooked.isNotEmpty) HomeLastCooked(recipe: cooked.first),
              HomeSectionHeader(
                icon: Icons.grid_view_rounded,
                title: 'Kategorie receptů',
                actionLabel: 'Zobrazit všechny',
                onAction: () => context.go(Routes.recipes),
              ),
              if (recipes.isNotEmpty)
                HomeCategoryHighlights(
                  onGrill: () =>
                      _startFromTile(() => _togglePrep(PrepMethod.grill)),
                  onSunday: () =>
                      _startFromTile(() => _toggleOccasion('Nedělní oběd')),
                  onDeli: () => _startFromTile(() => _toggleGroup('lahudky')),
                ),
              if (recipes.isNotEmpty)
                QuickChoices(
                  recipes: recipes,
                  select: (filter) => _startFromTile(() => _setFilters(filter)),
                  onPantry: () => context.push(Routes.pantry),
                ),
              if (recipesAsync.isLoading && recipes.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (recipes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _FirstRecipeCard(
                    onTap: () => context.push(Routes.newRecipe),
                  ),
                )
              else ...[
                const HomeSectionHeader(
                  icon: Icons.view_module_outlined,
                  title: 'Všechny kategorie',
                ),
                GroupGrid(
                  recipes: recipes,
                  // Kategorie se kombinuje s ostatními filtry.
                  onSelected: (group) =>
                      _startFromTile(() => _toggleGroup(group.id)),
                ),
              ],
              HomeSectionHeader(
                icon: Icons.local_fire_department_rounded,
                title: 'Oblíbené recepty',
                actionLabel: 'Zobrazit všechny',
                onAction: () => context.push(Routes.favorites),
              ),
              FavoritesStrip(recipes: favorites),
              if (recipes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: _Recommended(items: picks!),
                ),
              const HomeSectionHeader(
                icon: Icons.apps_rounded,
                title: 'Další funkce',
              ),
              SizedBox(
                height: 116,
                child: ListView(
                  key: const PageStorageKey('home-features-row'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final tile in [
                      _FeatureTile(
                        icon: Icons.auto_awesome_rounded,
                        title: 'AI kuchař',
                        badge: aiBadge,
                        subtitle: 'Poradí, upraví, vymyslí',
                        onTap: () => context.push(Routes.ai),
                      ),
                      _FeatureTile(
                        icon: Icons.travel_explore_rounded,
                        title: 'Hledat recepty',
                        badge: aiBadge,
                        subtitle: 'Na internetu, se zdroji',
                        onTap: () => context.push(Routes.webSearch),
                      ),
                      _FeatureTile(
                        icon: Icons.favorite_border_rounded,
                        title: 'Mám chuť',
                        subtitle: wishCount > 0
                            ? 'Přání: $wishCount'
                            : 'Na co má rodina chuť',
                        onTap: () => context.push(Routes.wishes),
                      ),
                      _FeatureTile(
                        icon: Icons.add_rounded,
                        title: 'Nový recept',
                        subtitle: 'Napsat vlastní',
                        onTap: () => context.push(Routes.newRecipe),
                      ),
                      _FeatureTile(
                        icon: Icons.download_rounded,
                        title: 'Import receptu',
                        subtitle: 'Text, odkaz, video, fotka',
                        onTap: () => context.push(Routes.importRecipe),
                      ),
                      _FeatureTile(
                        icon: Icons.sell_outlined,
                        title: 'Akce',
                        subtitle: 'Letáky v Sušici',
                        onTap: () => context.push(Routes.offers),
                      ),
                      _FeatureTile(
                        icon: Icons.local_offer_outlined,
                        title: 'Recepty z akcí',
                        subtitle: 'Levně v Sušici',
                        onTap: () => context.push(Routes.saleRecipes),
                      ),
                      _FeatureTile(
                        icon: Icons.kitchen_outlined,
                        title: 'Co mám doma',
                        subtitle: 'Recepty z toho, co máš',
                        onTap: () => context.push(Routes.pantry),
                      ),
                      _FeatureTile(
                        icon: Icons.thermostat_rounded,
                        title: 'Teploty',
                        subtitle: 'Jádro, sous-vide',
                        onTap: () => context.push(Routes.temperatures),
                      ),
                      _FeatureTile(
                        icon: Icons.edit_note_rounded,
                        title: 'Kuchařský deník',
                        subtitle: 'Časy, fotky, zlepšení',
                        onTap: () => context.push(Routes.diary),
                      ),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: SizedBox(width: 150, child: tile),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _results(List<Recipe> all, List<Recipe> results) {
    final f = _filters;
    final chips = <(String, VoidCallback)>[
      if (f.query.trim().isNotEmpty)
        (
          '„${f.query.trim()}“',
          () {
            _search.clear();
            _setFilters(f.copyWith(query: ''));
          },
        ),
      for (final g in recipeGroups)
        if (f.groups.contains(g.id)) (g.label, () => _toggleGroup(g.id)),
      for (final p in PrepMethod.values)
        if (f.prep.contains(p)) (p.label, () => _togglePrep(p)),
      for (final t in TimeFilter.values)
        if (f.times.contains(t))
          (
            f.timeMode == TimeMode.active ? '${t.label} práce' : t.label,
            () => _toggleTime(t),
          ),
      for (final o in occasionTags)
        if (f.occasions.contains(o)) (o, () => _toggleOccasion(o)),
      for (final c in f.cuisines) (c, () => _toggleCuisine(c)),
      for (final t in f.tags) (t, () => _toggleTag(t)),
      if (f.withoutPhoto)
        ('Bez fotky', () => _setFilters(f.copyWith(withoutPhoto: false))),
    ];
    final misses = results.isEmpty
        ? f.nearMisses(all)
        : const <(Recipe, String)>[];
    return [
      const SizedBox(height: 14),
      _ActiveFilters(chips: chips, onClearAll: _clearAll),
      _GroupPills(selected: f.groups, onToggle: _toggleGroup),
      HomeSectionHeader(
        icon: Icons.manage_search_rounded,
        title: 'Nalezeno: ${receptyCount(results.length)}',
      ),
      if (results.isEmpty)
        _NoResults(misses: misses, timeMode: f.timeMode)
      else
        RecipeResultsGrid(recipes: results, timeMode: f.timeMode),
    ];
  }
}
