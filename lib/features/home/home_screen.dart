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
import '../kitchen/serving_time.dart';
import '../sync/sync_status.dart';
import 'home_editorial.dart';
import 'home_widgets.dart';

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

  void _focusSearch() {
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
    _searchFocus.requestFocus();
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
    final featured = results == null ? recommendFor(recipes, now) : null;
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
              onMenu: () => context.push(Routes.more),
              onSearch: _focusSearch,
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
                onAction: () => context.go(Routes.favorites),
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
                        subtitle: 'Recepty z toho, co máte',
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

class _Header extends StatelessWidget {
  const _Header({
    required this.onMenu,
    required this.onSearch,
    required this.onAlerts,
    required this.alertDot,
  });

  final VoidCallback onMenu;
  final VoidCallback onSearch;
  final VoidCallback onAlerts;
  final bool alertDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 10, 3),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.outlineSoft)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Nabídka',
            onPressed: onMenu,
            icon: const Icon(Icons.menu_rounded, size: 28),
          ),
          const SizedBox(width: 2),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      text: 'HINKredience',
                      children: [
                        TextSpan(
                          text: '°',
                          style: TextStyle(color: AppColors.copper),
                        ),
                      ],
                    ),
                    semanticsLabel: 'HINKredience°',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 22,
                      fontFamily: homeEditorialSerif,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                Text(
                  'Moje kuchařka',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
          _RoundButton(
            tooltip: 'Hledat',
            icon: Icons.search_rounded,
            onTap: onSearch,
          ),
          const SizedBox(width: 8),
          _RoundButton(
            tooltip: 'Upozornění a rodina',
            icon: Icons.notifications_none_rounded,
            onTap: onAlerts,
            dot: alertDot,
          ),
          const SizedBox(width: 8),
          const DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.cardRaised,
              shape: BoxShape.circle,
            ),
            child: SyncStatusButton(),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.dot = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.cardRaised,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 24, color: AppColors.text),
                if (dot)
                  Positioned(
                    top: 10,
                    right: 11,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: AppColors.copper,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.name,
    required this.search,
    required this.focus,
    required this.onChanged,
    required this.onClear,
  });

  final String name;
  final TextEditingController search;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            image: const DecorationImage(
              image: AssetImage('assets/images/hero.webp'),
              fit: BoxFit.cover,
              opacity: .25,
            ),
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.background,
                  Color(0xAA120D09),
                  Color(0x28120D09),
                ],
                stops: [0, .48, 1],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.trim().isEmpty ? 'Ahoj' : 'Ahoj ${name.trim()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.copperGold,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Co dnes vaříme?',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: AppText.scriptFamily,
                            color: AppColors.text,
                            fontSize: 37,
                            height: 1.18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const FractionallySizedBox(
                        widthFactor: .66,
                        child: CustomPaint(
                          painter: _Swoosh(),
                          child: SizedBox(height: 9),
                        ),
                      ),
                    ],
                  ),
                ),
                HinkulinHeroFigure(
                  size: hinkulinSize(
                    context,
                    base: 114,
                    widthShare: .28,
                    heightShare: .17,
                  ),
                ),
              ],
            ),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: search,
          builder: (context, value, _) => TextField(
            controller: search,
            focusNode: focus,
            textInputAction: TextInputAction.search,
            onChanged: onChanged,
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: 'Hledat recept, surovinu nebo štítek…',
              hintStyle: const TextStyle(color: AppColors.textSecondary),
              filled: true,
              fillColor: AppColors.card,
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
              prefixIcon: const Padding(
                padding: EdgeInsets.only(left: 14, right: 8),
                child: Icon(Icons.search_rounded, size: 25),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 50),
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Vymazat hledání',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: onClear,
                    ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: const BorderSide(
                  color: AppColors.outline,
                  width: 1.3,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: const BorderSide(
                  color: AppColors.copper,
                  width: 1.6,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Swoosh extends CustomPainter {
  const _Swoosh();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .11, 6)
      ..quadraticBezierTo(size.width * .55, -3, size.width, 3)
      ..quadraticBezierTo(size.width * .48, 2, size.width * .11, 9)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.copper);
  }

  @override
  bool shouldRepaint(_Swoosh oldDelegate) => false;
}

/// Skupiny filtrů na hlavní obrazovce.
enum _FilterSection {
  prep('Spotřebič', Icons.soup_kitchen_outlined),
  time('Čas', Icons.schedule_rounded),
  occasion('Příležitost', Icons.star_outline_rounded),
  cuisine('Kuchyně', Icons.public_rounded);

  const _FilterSection(this.label, this.icon);

  final String label;
  final IconData icon;

  String get title => switch (this) {
    prep => 'Spotřebič',
    time => 'Podle času',
    occasion => 'Podle příležitosti',
    cuisine => 'Světová kuchyně',
  };

  int count(RecipeFilters f) => switch (this) {
    prep => f.prep.length,
    time => f.times.length,
    occasion => f.occasions.length,
    cuisine => f.cuisines.length,
  };
}

/// Jedna klidná řada: čtyři tlačítka, volby se otevřou ve spodním panelu.
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.hasCuisines,
    required this.onOpen,
  });

  final RecipeFilters filters;
  final bool hasCuisines;
  final ValueChanged<_FilterSection> onOpen;

  @override
  Widget build(BuildContext context) {
    final sections = [
      for (final s in _FilterSection.values)
        if (s != _FilterSection.cuisine || hasCuisines) s,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      child: Row(
        children: [
          for (final (i, s) in sections.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _FilterButton(
                section: s,
                count: s.count(filters),
                onTap: () => onOpen(s),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.section,
    required this.count,
    required this.onTap,
  });

  final _FilterSection section;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    final fg = active ? AppColors.copperGold : AppColors.text;
    return Semantics(
      button: true,
      label: active ? '${section.title}, vybráno $count' : section.title,
      excludeSemantics: true,
      child: Material(
        color: active ? AppColors.accentTint : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.m),
        child: InkWell(
          key: Key('filter-open-${section.name}'),
          borderRadius: BorderRadius.circular(AppRadius.m),
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            section.icon,
                            size: 15,
                            color: active
                                ? AppColors.copperGold
                                : AppColors.copper,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            section.label,
                            maxLines: 1,
                            style: TextStyle(
                              color: fg,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (active) const SizedBox(width: 12),
                        ],
                      ),
                    ),
                  ),
                ),
                if (active)
                  Positioned(
                    top: 3,
                    right: 3,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      height: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.copper,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          color: AppColors.onAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Spodní panel s volbami jedné skupiny filtrů. Výběr se projeví hned.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.section,
    required this.cuisines,
    required this.read,
    required this.onTogglePrep,
    required this.onToggleTime,
    required this.onTimeMode,
    required this.onToggleOccasion,
    required this.onToggleCuisine,
  });

  final _FilterSection section;
  final List<String> cuisines;
  final RecipeFilters Function() read;
  final ValueChanged<PrepMethod> onTogglePrep;
  final ValueChanged<TimeFilter> onToggleTime;
  final ValueChanged<TimeMode> onTimeMode;
  final ValueChanged<String> onToggleOccasion;
  final ValueChanged<String> onToggleCuisine;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  void _then(VoidCallback change) {
    change();
    setState(() {});
  }

  List<Widget> _options(RecipeFilters f) => switch (widget.section) {
    _FilterSection.prep => [
      for (final p in PrepMethod.values)
        FilterPill(
          key: Key('prep-${p.name}'),
          iconAsset: p.iconAsset,
          icon: p.icon,
          label: p.label,
          selected: f.prep.contains(p),
          onTap: () => _then(() => widget.onTogglePrep(p)),
        ),
    ],
    _FilterSection.time => [
      for (final t in TimeFilter.values)
        FilterPill(
          key: Key('time-${t.name}'),
          label: t.label,
          selected: f.times.contains(t),
          onTap: () => _then(() => widget.onToggleTime(t)),
        ),
    ],
    _FilterSection.occasion => [
      for (final o in occasionTags)
        FilterPill(
          label: o,
          selected: f.occasions.contains(o),
          onTap: () => _then(() => widget.onToggleOccasion(o)),
        ),
    ],
    _FilterSection.cuisine => [
      for (final c in widget.cuisines)
        FilterPill(
          key: Key('cuisine-$c'),
          label: c.replaceAll(RegExp(r'\s+kuchyně$'), ''),
          selected: f.cuisines.contains(c),
          onTap: () => _then(() => widget.onToggleCuisine(c)),
        ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final f = widget.read();
    final section = widget.section;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(section.icon, size: 22, color: AppColors.copper),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    section.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            if (section == _FilterSection.time) ...[
              const SizedBox(height: 14),
              // Na úzkém telefonu se přepínač zmenší, nepřeteče.
              Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _TimeModeSwitch(
                    mode: f.timeMode,
                    onChanged: (m) => _then(() => widget.onTimeMode(m)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: _options(f)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('filter-done'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Hotovo'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Řada filtrů s nadpisem. Tlačítka se posouvají vodorovně; pravý okraj
/// mizí do ztracena, aby bylo vidět, že řada pokračuje.
class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 16, 6),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.copper),
              const SizedBox(width: 7),
              Text(
                title,
                maxLines: 1,
                style: const TextStyle(fontSize: 14.5, color: AppColors.text),
              ),
            ],
          ),
        ),
        _EdgeFade(
          child: SizedBox(
            height: 40,
            child: ListView.separated(
              key: PageStorageKey('home-filter-row-$title'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(left: 16, right: 28),
              itemCount: children.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) => children[index],
            ),
          ),
        ),
      ],
    );
  }
}

/// Jemné ztmavení pravého okraje vodorovné řady.
class _EdgeFade extends StatelessWidget {
  const _EdgeFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0, 0.93, 1],
      ).createShader(rect),
      child: child,
    );
  }
}

/// Přepínač „Celkový čas | Aktivní práce“.
class _TimeModeSwitch extends StatelessWidget {
  const _TimeModeSwitch({required this.mode, required this.onChanged});

  final TimeMode mode;
  final ValueChanged<TimeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.cardRaised,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final m in TimeMode.values)
            Semantics(
              button: true,
              selected: m == mode,
              child: InkWell(
                key: Key('time-mode-${m.name}'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => onChanged(m),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: m == mode ? AppColors.copper : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    m.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: m == mode
                          ? AppColors.onAccent
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Zvolené filtry – každý jde jedním klepnutím odebrat – a „Vymazat vše“.
class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters({required this.chips, required this.onClearAll});

  final List<(String, VoidCallback)> chips;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Aktivní filtry: ${chips.length}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                key: const Key('clear-all-filters'),
                onPressed: onClearAll,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                label: const Text('Vymazat vše'),
                style: TextButton.styleFrom(foregroundColor: AppColors.copper),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (label, onRemove) in chips)
                Semantics(
                  button: true,
                  label: 'Odebrat filtr $label',
                  excludeSemantics: true,
                  child: Material(
                    color: AppColors.copper,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      key: Key('remove-filter-$label'),
                      customBorder: const StadiumBorder(),
                      onTap: onRemove,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 36),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: Colors.black,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kategorie jako filtr (při aktivním filtrování místo mřížky karet).
class _GroupPills extends StatelessWidget {
  const _GroupPills({required this.selected, required this.onToggle});

  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: _FilterRow(
        icon: Icons.grid_view_rounded,
        title: 'Kategorie',
        children: [
          for (final g in recipeGroups)
            FilterPill(
              key: Key('group-${g.id}'),
              iconAsset: g.iconAsset,
              label: g.label,
              selected: selected.contains(g.id),
              onTap: () => onToggle(g.id),
            ),
        ],
      ),
    );
  }
}

/// Prázdný výsledek: vysvětlí, proč nic nevyhovuje, a ukáže recepty, kterým
/// chybí splnit jen jedna podmínka.
class _NoResults extends StatelessWidget {
  const _NoResults({required this.misses, required this.timeMode});

  final List<(Recipe, String)> misses;
  final TimeMode timeMode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Všem zvoleným podmínkám neodpovídá žádný recept. Recept bez '
            'uvedeného času se do časových filtrů nezapočítá.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          if (misses.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Téměř vyhovují',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 6),
            for (final (recipe, reason) in misses)
              ListTile(
                key: Key('near-miss-${recipe.id}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.copper,
                ),
                title: Text(recipe.title),
                subtitle: Text(
                  'Nevyhovuje: $reason',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                onTap: () => context.push(Routes.recipe(recipe.id)),
              ),
          ],
        ],
      ),
    );
  }
}

class _CookingNow extends StatelessWidget {
  const _CookingNow({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: HkCard(
        onTap: onTap,
        child: Row(
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              color: AppColors.copperGold,
              size: 30,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rozvařeno',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              'Pokračovat',
              style: TextStyle(color: AppColors.copperGold),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Štítek v rohu („Brzy“, „Vypnuto“); dlaždice se štítkem je ztlumená.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return HkCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Stack(
        children: [
          Opacity(
            opacity: badge != null ? 0.55 : 1,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: AppColors.copperGold, size: 32),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (badge != null)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.background.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    color: AppColors.copperGold,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FirstRecipeCard extends StatelessWidget {
  const _FirstRecipeCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HkCard(
      onTap: onTap,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              gradient: AppColors.copperGradient,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.add_rounded,
              color: AppColors.onAccent,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Přidej první recept',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                const Text(
                  'Kuchařka je zatím prázdná. Začni tím, co umíš nejlíp.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Recommended extends StatelessWidget {
  const _Recommended({required this.items});

  final List<Recommendation> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Doporučujeme dnes'),
        SizedBox(
          height: 214,
          child: ListView.separated(
            key: const PageStorageKey('home-recommended-row'),
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final recipe = items[index].recipe;
              final reason = items[index].reasons.firstOrNull;
              return SizedBox(
                width: 168,
                child: HkCard(
                  padding: EdgeInsets.zero,
                  onTap: () => context.push(Routes.recipe(recipe.id)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(17),
                          ),
                          child: RecipeCover(recipe: recipe),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              recipe.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            if (reason != null)
                              Text(
                                reason,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.copperGold,
                                  fontSize: 12.5,
                                ),
                              )
                            else
                              RecipeMetaLine(recipe: recipe),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Karta chytré aktualizace: stahování na pozadí, „Nainstalovat“, nebo
/// u webové verze „Načíst novou verzi“. Bez nové verze se nezobrazí.
class UpdateCard extends ConsumerWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(appUpdaterProvider);
    final updater = ref.read(appUpdaterProvider.notifier);
    String mb(int bytes) => '${(bytes / 1048576).toStringAsFixed(0)} MB';
    final (
      String title,
      String detail,
      IconData icon,
      VoidCallback? onTap,
    ) = switch (update.phase) {
      UpdatePhase.none => ('', '', Icons.check, null),
      UpdatePhase.waitingForWifi => (
        'Nová verze ${update.build}',
        'Stáhne se sama na Wi-Fi'
            '${update.size > 0 ? ' (${mb(update.size)})' : ''}'
            ' · klepnutím stáhnete hned',
        Icons.wifi_rounded,
        updater.downloadNow,
      ),
      UpdatePhase.downloading => (
        'Stahuji novou verzi ${update.build}…',
        update.progress == null
            ? 'na pozadí, aplikaci můžete dál používat'
            : '${(update.progress! * 100).round()} % · na pozadí',
        Icons.downloading_rounded,
        null,
      ),
      UpdatePhase.ready => (
        'Nová verze ${update.build} je připravená',
        update.message.isNotEmpty
            ? update.message
            : 'Klepněte na Nainstalovat a potvrďte instalaci',
        Icons.system_update_rounded,
        updater.install,
      ),
      UpdatePhase.failed => (
        'Novou verzi se nepodařilo stáhnout',
        update.message,
        Icons.error_outline_rounded,
        updater.downloadNow,
      ),
      UpdatePhase.webReload => (
        'Je venku nová verze ${update.build}',
        'Načte se sama při dalším návratu do aplikace · klepnutím hned',
        Icons.refresh_rounded,
        updater.reloadNow,
      ),
    };
    if (update.phase == UpdatePhase.none) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: HkCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.copperGold, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        detail,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (update.phase == UpdatePhase.ready)
                  FilledButton(
                    onPressed: updater.install,
                    child: const Text('Nainstalovat'),
                  ),
              ],
            ),
            if (update.phase == UpdatePhase.downloading) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: update.progress),
            ],
          ],
        ),
      ),
    );
  }
}
