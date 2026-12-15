import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/formatters.dart';
import '../../core/material.dart';
import '../../core/recipe_groups.dart';
import '../../core/widgets.dart';
import '../../data/recipe.dart';
import 'home_widgets.dart' show RecipeHeartButton, RecipeArtwork;

const homeEditorialSerif = 'NotoSerifHome';
const _cream = AppColors.text;
const _copper = AppColors.copper;

/// Výběr se opírá o živý seznam a identitu receptu. Při změně pořadí
/// po přidání srdíčka tak zůstane tlačítko vždy u zobrazeného jídla.
class HomeDishDeck extends StatefulWidget {
  const HomeDishDeck({super.key, required this.recipes});

  final List<Recipe> recipes;

  @override
  State<HomeDishDeck> createState() => _HomeDishDeckState();
}

class _HomeDishDeckState extends State<HomeDishDeck> {
  String? _selected;
  double _drag = 0;

  void _pick(int i) {
    final list = widget.recipes;
    if (list.isNotEmpty) setState(() => _selected = list[i % list.length].id);
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.recipes;
    if (list.isEmpty) return const SizedBox.shrink();
    final index = list.indexWhere((r) => r.id == _selected);
    final current = index < 0 ? 0 : index;
    final r = list[current];
    final motion = !MediaQuery.disableAnimationsOf(context);
    return Column(
      children: [
        GestureDetector(
          onHorizontalDragStart: list.length < 2 ? null : (_) => _drag = 0,
          onHorizontalDragUpdate: list.length < 2
              ? null
              : (d) => _drag += d.delta.dx,
          onHorizontalDragEnd: list.length < 2
              ? null
              : (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (_drag.abs() > 36 || v.abs() > 350) {
                    _pick(current + ((v.abs() > 350 ? v : _drag) < 0 ? 1 : -1));
                  }
                },
          child: AnimatedSwitcher(
            duration: motion
                ? const Duration(milliseconds: 220)
                : Duration.zero,
            child: HomeDishCard(
              key: ValueKey(r.id),
              recipe: r,
              caption: 'Tip z kuchařky',
              onOpen: () => context.push(Routes.recipe(r.id)),
              onCook: () => context.push(Routes.cook(r.id)),
            ),
          ),
        ),
        if (list.length > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < list.length; i++)
                Semantics(
                  selected: current == i,
                  button: true,
                  label: 'Tip ${i + 1} z ${list.length}, ${list[i].title}',
                  child: InkWell(
                    key: ValueKey('dish-pick-$i'),
                    onTap: () => _pick(i),
                    borderRadius: BorderRadius.circular(15),
                    child: SizedBox(
                      width: 41,
                      height: 34,
                      child: Center(
                        child: AnimatedContainer(
                          duration: motion
                              ? const Duration(milliseconds: 185)
                              : Duration.zero,
                          width: i == current ? 24 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: i == current ? _copper : AppColors.outline,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class HomeDishCard extends StatelessWidget {
  const HomeDishCard({
    super.key,
    required this.recipe,
    required this.caption,
    required this.onOpen,
    required this.onCook,
  });

  final Recipe recipe;
  final String caption;
  final VoidCallback onOpen;
  final VoidCallback onCook;

  @override
  Widget build(BuildContext context) {
    final minutes = minutesOf(recipe, TimeMode.total);
    final illustrated = dishIllustration(recipe) != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(23),
          side: const BorderSide(color: AppColors.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: recipe.photos.isNotEmpty || illustrated
                    ? RecipeCover(recipe: recipe)
                    : const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(.6, -.5),
                            radius: 1.35,
                            colors: [Color(0xFF744225), Color(0xFF24180F)],
                          ),
                        ),
                        child: Align(
                          alignment: Alignment(.82, -.26),
                          child: Icon(
                            Icons.menu_book_rounded,
                            size: 86,
                            color: Color(0x4FFFD391),
                          ),
                        ),
                      ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x19140C05),
                      Color(0x1C140C05),
                      Color(0xCE130C06),
                      Color(0xFA120B06),
                    ],
                    stops: [0, .28, .71, 1],
                  ),
                ),
              ),
            ),
            InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(17, 12, 14, 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xDA170F08),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 7,
                                horizontal: 11,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 16,
                                    color: _copper,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      illustrated
                                          ? '$caption  ·  Ilustrace AI'
                                          : caption,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        RecipeHeartButton(recipe: recipe),
                      ],
                    ),
                    SizedBox(
                      height: (MediaQuery.sizeOf(context).height * .072)
                          .clamp(34.0, 76.0)
                          .toDouble(),
                    ),
                    Text(
                      recipe.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _cream,
                        fontFamily: homeEditorialSerif,
                        fontWeight: FontWeight.w700,
                        fontSize: 25,
                        height: 1.16,
                        shadows: [Shadow(blurRadius: 9, color: Colors.black)],
                      ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, bounds) {
                        final info = Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            if (minutes != null && minutes > 0)
                              _stat(
                                Icons.schedule_rounded,
                                formatMinutes(minutes),
                              ),
                            if (recipe.servings > 0)
                              _stat(
                                Icons.people_outline_rounded,
                                recipe.yieldText,
                              ),
                          ],
                        );
                        final action = FilledButton.icon(
                          key: const Key('home-dish-action'),
                          onPressed: recipe.steps.isEmpty ? onOpen : onCook,
                          icon: Icon(
                            recipe.steps.isEmpty
                                ? Icons.menu_book_rounded
                                : Icons.play_arrow_rounded,
                            size: 21,
                          ),
                          label: Text(
                            recipe.steps.isEmpty
                                ? 'Otevřít recept'
                                : 'Vaříme spolu',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: _copper,
                            foregroundColor: AppColors.onAccent,
                            textStyle: const TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            minimumSize: const Size(0, 46),
                            shape: const StadiumBorder(),
                          ),
                        );
                        if (bounds.maxWidth < 303 ||
                            MediaQuery.textScalerOf(context).scale(14) > 16) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [info, const SizedBox(height: 8), action],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: info),
                            const SizedBox(width: 8),
                            action,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: AppColors.copperGold),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: _cream,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class QuickChoices extends StatelessWidget {
  const QuickChoices({
    super.key,
    required this.recipes,
    required this.select,
    required this.onPantry,
  });

  final List<Recipe> recipes;
  final ValueChanged<RecipeFilters> select;
  final VoidCallback onPantry;

  @override
  Widget build(BuildContext context) {
    const choices = [
      (
        'Po práci',
        Icons.schedule_rounded,
        'categories/testoviny',
        RecipeFilters(times: {TimeFilter.upTo40}),
      ),
      (
        'Z trouby',
        Icons.kitchen_rounded,
        'home-roast',
        RecipeFilters(prep: {PrepMethod.oven}),
      ),
      (
        'Pro děti',
        Icons.favorite_outline_rounded,
        'categories/prilohy',
        RecipeFilters(occasions: {'Pro děti'}),
      ),
      (
        'Sladké',
        Icons.cake_outlined,
        'categories/sladka',
        RecipeFilters(groups: {'sladka'}),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = constraints.maxWidth > 690
              ? 4
              : constraints.maxWidth < 250
              ? 1
              : 2;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (label, icon, asset, filter) in choices)
                    SizedBox(
                      width: (constraints.maxWidth - 10 * (count - 1)) / count,
                      child: _ChoiceTile(
                        label: label,
                        icon: icon,
                        asset: asset,
                        matches: filter.apply(recipes),
                        onTap: () => select(filter),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 11),
              Material(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: AppColors.outline),
                ),
                color: AppColors.card,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: onPantry,
                  leading: const Icon(
                    Icons.kitchen_outlined,
                    color: AppColors.copperGold,
                  ),
                  title: const Text(
                    'Co mám doma',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Najít jídlo podle surovin a času'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.icon,
    required this.asset,
    required this.matches,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final String asset;
  final List<Recipe> matches;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final withPicture = matches.where((r) => r.photos.isNotEmpty).firstOrNull;
    return Semantics(
      button: true,
      label: '$label, ${receptyCount(matches.length)}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(17),
          side: const BorderSide(color: AppColors.outlineSoft),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('quick-$label'),
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: withPicture != null
                    ? RecipeCover(recipe: withPicture)
                    : Image.asset(
                        'assets/images/$asset.webp',
                        fit: BoxFit.cover,
                      ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: AppColors.photoScrim),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 62, 9, 12),
                child: Row(
                  children: [
                    Icon(icon, color: AppColors.copperGold, size: 21),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: _cream,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          shadows: [Shadow(blurRadius: 5, color: Colors.black)],
                        ),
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

class HomeCategoryHighlights extends StatelessWidget {
  const HomeCategoryHighlights({
    super.key,
    required this.onGrill,
    required this.onSunday,
    required this.onDeli,
  });

  final VoidCallback onGrill;
  final VoidCallback onSunday;
  final VoidCallback onDeli;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _CategoryPhoto(
            label: 'Gril',
            asset: 'assets/images/home-grill.webp',
            onTap: onGrill,
            tileId: 'grill',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _CategoryPhoto(
            label: 'Nedělní oběd',
            asset: 'assets/images/home-sunday.webp',
            onTap: onSunday,
            tileId: 'sunday',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _CategoryPhoto(
            label: 'Lahůdky',
            asset: 'assets/images/home-deli.webp',
            onTap: onDeli,
            tileId: 'deli',
          ),
        ),
      ],
    ),
  );
}

class _CategoryPhoto extends StatelessWidget {
  const _CategoryPhoto({
    required this.label,
    required this.asset,
    required this.onTap,
    required this.tileId,
  });

  final String label;
  final String asset;
  final String tileId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: AppColors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      child: InkWell(
        key: Key('home-highlight-$tileId'),
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                asset,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppColors.photoScrim),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 112),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(9, 68, 6, 9),
                child: Align(
                  alignment: AlignmentDirectional.bottomStart,
                  heightFactor: 1,
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: _cream,
                      fontFamily: homeEditorialSerif,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      height: 1.12,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class HomeLastCooked extends StatelessWidget {
  const HomeLastCooked({super.key, required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(color: AppColors.outlineSoft, height: 1),
        const SizedBox(height: 14),
        const Text(
          'Naposledy vařené',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
        ),
        const SizedBox(height: 9),
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('home-last-cooked'),
            borderRadius: BorderRadius.circular(11),
            onTap: () => context.push(Routes.recipe(recipe.id)),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: SizedBox(
                    width: 76,
                    height: 53,
                    child: RecipeArtwork(recipe: recipe),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    recipe.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: homeEditorialSerif,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: _copper),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
