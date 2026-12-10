import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/formatters.dart';
import '../../core/material.dart';
import '../../core/recipe_groups.dart';
import '../../core/widgets.dart';
import '../../data/recipe.dart';

const homeEditorialSerif = 'NotoSerifHome';
const _cream = Color(0xFFFFEFE0);
const _copper = Color(0xFFDC9B6D);
const homeRoastPhoto = 'assets/images/home-roast.webp';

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
    final group = groupOf(recipe);
    final image = group.id == 'drubez' ? homeRoastPhoto : group.asset;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.outlineSoft),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: recipe.photos.isNotEmpty
                    ? RecipeCover(recipe: recipe)
                    : image != null
                    ? Image.asset(
                        image,
                        fit: BoxFit.cover,
                        alignment: Alignment.centerRight,
                      )
                    : const PhotoPlaceholder(),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Color(0x000D0907),
                      Color(0x3D0D0907),
                      Color(0xE60D0907),
                    ],
                    stops: [0, 0.26, 0.74],
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 232),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(17, 26, 18, 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      caption,
                      style: const TextStyle(
                        color: _cream,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(width: 29, height: 2, color: _copper),
                    const SizedBox(height: 9),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      heightFactor: 1,
                      child: InkWell(
                        onTap: onOpen,
                        borderRadius: BorderRadius.circular(6),
                        child: Text(
                          recipe.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _cream,
                            fontFamily: homeEditorialSerif,
                            fontWeight: FontWeight.w700,
                            fontSize: 29,
                            height: 1.12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 13),
                    Wrap(
                      spacing: 13,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.icon(
                          key: const Key('home-dish-action'),
                          onPressed: recipe.steps.isEmpty ? onOpen : onCook,
                          style: FilledButton.styleFrom(
                            backgroundColor: _copper,
                            foregroundColor: AppColors.onAccent,
                            textStyle: const TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: Icon(
                            recipe.steps.isEmpty
                                ? Icons.menu_book_rounded
                                : Icons.soup_kitchen_outlined,
                            size: 19,
                          ),
                          label: Text(
                            recipe.steps.isEmpty
                                ? 'Otevřít recept'
                                : 'Vaříme spolu',
                          ),
                        ),
                        if (minutes != null && minutes > 0)
                          Text(
                            'Celkem ${formatMinutes(minutes)}',
                            style: const TextStyle(
                              color: _cream,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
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
                    child: recipe.photos.isNotEmpty
                        ? RecipeCover(recipe: recipe)
                        : groupOf(recipe).asset != null
                        ? Image.asset(groupOf(recipe).asset!, fit: BoxFit.cover)
                        : const PhotoPlaceholder(),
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
