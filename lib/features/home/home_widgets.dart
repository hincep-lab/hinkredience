import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/formatters.dart';
import '../../core/material.dart';
import '../../core/recipe_groups.dart';
import '../../core/widgets.dart';
import '../../data/recipe.dart';

/// Sdílené prvky nového vzhledu (domovská obrazovka, Recepty, Štítky).

const _cardRadius = 19.0;
const _cardBorder = AppColors.outlineSoft;

/// Nadpis sekce s ikonou a odkazem „Zobrazit všechny →“.
class HomeSectionHeader extends StatelessWidget {
  const HomeSectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 8),
      child: Row(
        children: [
          Icon(icon, color: AppColors.copper, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.copper,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(48, 44),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward_rounded, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Filtrační tlačítko s ikonou (Trouba, Do 30 min…).
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconAsset,
  });

  final String label;
  final IconData? icon;

  /// Obrysová ikona z předlohy (má přednost před [icon]).
  final String? iconAsset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onAccent : AppColors.text;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        // Bez obrysu: klidná plná plocha, vybraný filtr je oranžový.
        color: selected ? AppColors.copper : AppColors.cardRaised,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: icon == null && iconAsset == null ? 14 : 12,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (iconAsset != null) ...[
                    ImageIcon(
                      AssetImage(iconAsset!),
                      size: 22,
                      color: selected ? fg : AppColors.copperGold,
                    ),
                    const SizedBox(width: 7),
                  ] else if (icon != null) ...[
                    Icon(
                      icon,
                      size: 19,
                      color: selected ? fg : AppColors.copperGold,
                    ),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      color: fg,
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Recept s fotkou pro kartu skupiny: nejnověji upravený s fotkou.
Recipe? _photoRecipe(List<Recipe> recipes) {
  Recipe? best;
  for (final r in recipes) {
    if (r.photos.isEmpty) continue;
    if (best == null || r.updatedAt.isAfter(best.updatedAt)) best = r;
  }
  return best;
}

/// Fotografická karta skupiny receptů (Hovězí maso, Polévky…).
/// Dlaždice skupiny bez fotky: teplý přechod a velká ikona.
class _IconTile extends StatelessWidget {
  const _IconTile({required this.group});

  final RecipeGroup group;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.cardRaised, AppColors.accentTint],
        ),
      ),
      child: Align(
        alignment: const Alignment(0, -0.35),
        child: ImageIcon(
          AssetImage(group.iconAsset),
          size: 64,
          color: AppColors.copper.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

class GroupCard extends StatelessWidget {
  const GroupCard({
    super.key,
    required this.group,
    required this.recipes,
    required this.onTap,
  });

  final RecipeGroup group;

  /// Recepty v této skupině.
  final List<Recipe> recipes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photo = _photoRecipe(recipes);
    return Semantics(
      button: true,
      label: '${group.label}, ${receptyCount(recipes.length)}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_cardRadius),
          side: const BorderSide(color: _cardBorder),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (photo != null)
                RecipeCover(recipe: photo)
              else if (group.asset case final asset?)
                Image.asset(asset, fit: BoxFit.cover)
              else
                _IconTile(group: group),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.22, .7, 1],
                    colors: [
                      Color(0x00000000),
                      Color(0xA6120C08),
                      Color(0xFA120C08),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 10,
                bottom: 10,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            group.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontFamily: 'NotoSerifHome',
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              height: 1.14,
                              shadows: [
                                Shadow(blurRadius: 6, color: Colors.black),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            receptyCount(recipes.length),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mřížka skupin – na telefonu dvě karty vedle sebe.
class GroupGrid extends StatelessWidget {
  const GroupGrid({super.key, required this.recipes, required this.onSelected});

  final List<Recipe> recipes;
  final ValueChanged<RecipeGroup> onSelected;

  @override
  Widget build(BuildContext context) {
    final byGroup = {for (final g in recipeGroups) g.id: <Recipe>[]};
    for (final r in recipes) {
      if (r.isDeleted) continue;
      for (final id in groupIdsOf(r)) {
        byGroup[id]?.add(r);
      }
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 600
            ? 3
            : 2;
        const gap = 12.0;
        final width = constraints.maxWidth - 32;
        final cardWidth = (width - gap * (columns - 1)) / columns;
        final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
        final height = (cardWidth / 1.32)
            .clamp(112.0 * scale.clamp(1.0, 2.0), 300.0)
            .toDouble();
        final rows = <List<RecipeGroup>>[
          for (var i = 0; i < recipeGroups.length; i += columns)
            recipeGroups.sublist(
              i,
              (i + columns).clamp(0, recipeGroups.length),
            ),
        ];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              for (final (index, row) in rows.indexed)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: index == rows.length - 1 ? 0 : gap,
                  ),
                  child: SizedBox(
                    height: height,
                    // Neúplná poslední řada se roztáhne na celou šířku.
                    child: Row(
                      children: [
                        for (final (i, group) in row.indexed) ...[
                          if (i > 0) const SizedBox(width: gap),
                          Expanded(
                            child: GroupCard(
                              group: group,
                              recipes: byGroup[group.id]!,
                              onTap: () => onSelected(group),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Vlastní snímek, ilustrace stejného pokrmu nebo iniciály.
class RecipeArtwork extends StatelessWidget {
  const RecipeArtwork({super.key, required this.recipe});
  final Recipe recipe;

  static const _inks = [
    Color(0xFF77442A),
    Color(0xFF575335),
    Color(0xFF653944),
    Color(0xFF415553),
    Color(0xFF785334),
    Color(0xFF564357),
  ];

  @override
  Widget build(BuildContext context) {
    if (recipe.photos.isNotEmpty || dishIllustration(recipe) != null) {
      return RecipeCover(recipe: recipe);
    }
    final words = recipe.title
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    final initials = words
        .take(2)
        .map((w) => w.characters.first.toUpperCase())
        .join();
    final tone = recipe.title.runes.fold<int>(
      0,
      (a, b) => (a * 31 + b) % _inks.length,
    );
    return Semantics(
      label: 'Bez fotky',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_inks[tone], AppColors.backgroundSecondary],
          ),
        ),
        child: Center(
          child: FractionallySizedBox(
            widthFactor: .72,
            heightFactor: .72,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0x70F4CA95)),
              ),
              child: Center(
                child: FractionallySizedBox(
                  widthFactor: .64,
                  heightFactor: .64,
                  child: FittedBox(
                    child: Text(
                      initials.isEmpty ? '°' : initials,
                      style: AppText.script.copyWith(fontSize: 44),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Řádek může růst podle délky názvu i zvoleného písma v telefonu.
class RecipeListRow extends StatelessWidget {
  const RecipeListRow({super.key, required this.recipe});
  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final side = compact ? 58.0 : 82.0;
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.outlineSoft),
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.recipe(recipe.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 9, 5, 9),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(
                  dimension: side,
                  child: RecipeArtwork(recipe: recipe),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      groupOf(recipe).label,
                      style: const TextStyle(
                        color: AppColors.copperGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      recipe.title,
                      style: const TextStyle(
                        fontFamily: 'NotoSerifHome',
                        fontSize: 16,
                        height: 1.24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        _fact(Icons.schedule_rounded, timeLabelOf(recipe)),
                        _fact(Icons.restaurant_rounded, recipe.yieldText),
                        if (recipe.rating case final stars?)
                          _fact(Icons.star_rounded, formatQuantity(stars)),
                      ],
                    ),
                  ],
                ),
              ),
              RecipeHeartButton(recipe: recipe),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fact(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: AppColors.copperGold),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    ],
  );
}

/// Fotografická karta receptu se srdíčkem (oblíbené, výsledky hledání).
class RecipePhotoCard extends ConsumerWidget {
  const RecipePhotoCard({
    super.key,
    required this.recipe,
    this.showMeta = true,
    this.timeMode = TimeMode.total,
  });

  final Recipe recipe;
  final bool showMeta;

  /// Který čas ukázat pod názvem (celkový / aktivní práce).
  final TimeMode timeMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      color: AppColors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_cardRadius),
        side: const BorderSide(color: _cardBorder),
      ),
      child: InkWell(
        onTap: () => context.push(Routes.recipe(recipe.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RecipeArtwork(recipe: recipe),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: RecipeHeartButton(recipe: recipe),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recipe.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      height: 1.2,
                    ),
                  ),
                  // Hodnocení jen když ho recept opravdu má.
                  if (showMeta && recipe.rating != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 15,
                            color: AppColors.star,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            formatQuantity(recipe.rating!),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (showMeta)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 14,
                            color: AppColors.copperGold,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              [
                                groupOf(recipe).label,
                                timeLabelOf(recipe, mode: timeMode),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RecipeHeartButton extends ConsumerWidget {
  const RecipeHeartButton({super.key, required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = recipe.isFavorite;
    return Semantics(
      button: true,
      label: on ? 'Odebrat z oblíbených' : 'Přidat mezi oblíbené',
      excludeSemantics: true,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () async {
          final repository = await ref.read(recipeRepositoryProvider.future);
          await repository.setFavorite(recipe.id, !on);
        },
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0x99120C08),
            ),
            child: StatusMark(
              selected: on,
              child: Icon(
                on ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
                color: on ? AppColors.favorite : AppColors.text,
                size: 21,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Vodorovný pás oblíbených receptů.
class FavoritesStrip extends StatelessWidget {
  const FavoritesStrip({super.key, required this.recipes});

  final List<Recipe> recipes;

  @override
  Widget build(BuildContext context) {
    if (recipes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'Zatím nemáte oblíbené recepty. Přidáte je srdíčkem u receptu.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    return SizedBox(
      height:
          196 +
          (MediaQuery.textScalerOf(context).scale(15) - 15).clamp(0, 60) * 2.5,
      child: ListView.separated(
        key: const PageStorageKey('home-favorites-row'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: recipes.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) => SizedBox(
          width: 150,
          child: RecipePhotoCard(recipe: recipes[index], showMeta: false),
        ),
      ),
    );
  }
}

/// Mřížka receptů (výsledky hledání a filtrů).
class RecipeResultsGrid extends StatelessWidget {
  const RecipeResultsGrid({
    super.key,
    required this.recipes,
    this.timeMode = TimeMode.total,
  });

  final List<Recipe> recipes;
  final TimeMode timeMode;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 600
            ? 3
            : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio:
                0.78 /
                MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
          ),
          itemCount: recipes.length,
          itemBuilder: (context, index) =>
              RecipePhotoCard(recipe: recipes[index], timeMode: timeMode),
        );
      },
    );
  }
}

/// Samostatná stránka s recepty podle filtru (štítek, způsob přípravy).
class FilteredRecipesPage extends ConsumerWidget {
  const FilteredRecipesPage({
    super.key,
    required this.title,
    required this.filters,
  });

  final String title;
  final RecipeFilters filters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(recipesProvider).value ?? const <Recipe>[];
    final list = filters.apply(
      all,
    )..sort((a, b) => foldForSearch(a.title).compareTo(foldForSearch(b.title)));
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: list.isEmpty
          ? const EmptyState(
              icon: Icons.sell_outlined,
              title: 'Žádné recepty',
              message: 'Sem zatím žádný recept nepatří.',
            )
          : ListView(
              padding: const EdgeInsets.only(top: 8, bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Text(
                    receptyCount(list.length),
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                RecipeResultsGrid(recipes: list),
              ],
            ),
    );
  }
}
