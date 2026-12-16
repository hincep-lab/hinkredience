part of '../recipe_detail_screen.dart';

/// Kolikrát se recept vařil a jak dopadl naposledy (z deníku).
class _CookedLine extends ConsumerWidget {
  const _CookedLine({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(recipeDiaryProvider(recipe.id)).value ?? const [];
    if (history.isEmpty) return const SizedBox.shrink();
    final last = history.first;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: InkWell(
        onTap: () => context.push(Routes.diaryFor(recipe.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            'Vařeno ${history.length}× · naposledy ${diaryDate(last.cookedAt)}'
            '${last.toImprove.isEmpty ? '' : ' · zlepšit: ${last.toImprove}'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

/// Upozornění na souběžnou úpravu (telefon i ChatGPT / druhý telefon).
class _ConflictBanner extends ConsumerWidget {
  const _ConflictBanner({required this.recipe});

  final Recipe recipe;

  Future<void> _resolve(
    BuildContext context,
    WidgetRef ref, {
    required bool keepLocal,
  }) async {
    final repository = await ref.read(recipeRepositoryProvider.future);
    await repository.resolveConflict(recipe.id, keepLocal: keepLocal);
    if (!context.mounted) return;
    showMessage(
      context,
      keepLocal
          ? 'Ponechána vaše úprava. Druhá podoba je v historii verzí.'
          : 'Použita verze z jiného zařízení. Vaše úprava je v historii verzí.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conflict = ref.watch(recipeConflictProvider(recipe.id)).value;
    if (conflict == null) return const SizedBox.shrink();
    final other = conflict.recipe;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: HkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.call_split_rounded, color: AppColors.danger),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Recept byl změněn v telefonu i jinde',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Na serveru je jiná podoba (ChatGPT nebo druhý telefon)'
              '${other.title != recipe.title ? ': „${other.title}“' : ''}. '
              'Vyberte, kterou ponechat. Ta druhá se uloží do historie '
              'verzí, nic se neztratí.',
              style: const TextStyle(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: () => _resolve(context, ref, keepLocal: true),
                  child: const Text('Ponechat moji úpravu'),
                ),
                OutlinedButton(
                  onPressed: () => _resolve(context, ref, keepLocal: false),
                  child: const Text('Použít verzi ze serveru'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon(this.icon, {this.color});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.55),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 21, color: color ?? AppColors.text),
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: _CircleIcon(icon, color: color),
    );
  }
}

class _CircleBack extends StatelessWidget {
  const _CircleBack();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Zpět',
      onPressed: () => context.pop(),
      icon: const _CircleIcon(Icons.arrow_back_ios_new_rounded),
    );
  }
}

/// Malé tmavé tlačítko přes fotku (nepřebíjí hlavní oranžovou akci).
final _overPhoto = FilledButton.styleFrom(
  backgroundColor: AppColors.background.withValues(alpha: 0.78),
  foregroundColor: AppColors.text,
  minimumSize: const Size(0, 40),
  padding: const EdgeInsets.symmetric(horizontal: 14),
  textStyle: const TextStyle(
    fontFamily: 'Roboto',
    fontSize: 14,
    fontWeight: FontWeight.w600,
  ),
);

class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader({
    required this.recipe,
    required this.index,
    required this.onChanged,
    this.onMakeMain,
    this.onAddPhoto,
  });

  final Recipe recipe;
  final int index;
  final ValueChanged<int> onChanged;

  /// Udělá z fotky na dané pozici hlavní (první) fotku receptu.
  final ValueChanged<int>? onMakeMain;

  /// Recept bez fotky – otevře správu fotografií.
  final VoidCallback? onAddPhoto;

  @override
  Widget build(BuildContext context) {
    final photos = recipe.photos;
    if (photos.isEmpty) {
      if (dishIllustration(recipe) != null ||
          categoryIllustration(recipe) != null) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              fit: StackFit.expand,
              children: [
                RecipeCover(recipe: recipe, label: false),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, AppColors.scrimStrong],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 10, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            dishIllustration(recipe) != null
                                ? 'Ilustrace AI'
                                : 'Ilustrační',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                        if (onAddPhoto != null)
                          Flexible(
                            flex: 2,
                            child: FilledButton.icon(
                              key: const Key('add-main-photo'),
                              style: _overPhoto,
                              onPressed: onAddPhoto,
                              icon: const Icon(
                                Icons.add_a_photo_outlined,
                                size: 18,
                              ),
                              label: const Text('Přidat fotku'),
                            ),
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
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox.square(
                dimension: 68,
                child: RecipeArtwork(recipe: recipe),
              ),
            ),
            const SizedBox(width: 14),
            if (onAddPhoto != null)
              Flexible(
                child: OutlinedButton.icon(
                  key: const Key('add-main-photo'),
                  onPressed: onAddPhoto,
                  icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                  label: const Text('Přidat fotku'),
                ),
              ),
          ],
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          // Po změně hlavní fotky začne galerie znovu od první fotky.
          key: ValueKey(photos.first.id),
          itemCount: photos.length,
          onPageChanged: onChanged,
          itemBuilder: (context, i) => GestureDetector(
            onTap: () => openPhotoViewer(context, photos, initialIndex: i),
            child: Semantics(
              button: true,
              label: 'Zobrazit fotku přes celou obrazovku',
              child: RecipePhotoView(
                photo: photos[i],
                fallback: RecipeCover(
                  recipe: recipe.copyWith(photos: const []),
                ),
              ),
            ),
          ),
        ),
        if (photos.length > 1)
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, AppColors.scrimMedium],
                  stops: [0.7, 1],
                ),
              ),
            ),
          ),
        if (index > 0 && index < photos.length && onMakeMain != null)
          Positioned(
            right: 16,
            bottom: 36,
            child: FilledButton.tonalIcon(
              key: const Key('make-main-photo'),
              style: _overPhoto,
              onPressed: () => onMakeMain!(index),
              icon: const Icon(Icons.star_outline_rounded, size: 18),
              label: const Text('Nastavit jako hlavní'),
            ),
          ),
        if (photos.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 18,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < photos.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == index ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == index
                          ? AppColors.copperGold
                          : AppColors.text.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// Rozměr se zobrazuje jen tehdy, když jej recept pro plech skutečně uvádí.
final _sizedPanPattern = RegExp(
  r'^\s*plech\b.*?\d+(?:[.,]\d+)?\s*(?:cm\s*)?[×xX]\s*\d+(?:[.,]\d+)?\s*cm\b',
  caseSensitive: false,
);
bool _isSizedPan(String equipment) => _sizedPanPattern.hasMatch(equipment);

class _Meta extends StatelessWidget {
  const _Meta({
    required this.icon,
    required this.text,
    this.iconColor = AppColors.copperGold,
    this.bold = false,
    this.pill = false,
  });

  final IconData icon;
  final String text;
  final Color iconColor;
  final bool bold;
  final bool pill;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: pill ? AppColors.card : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      border: pill ? Border.all(color: AppColors.outlineSoft) : null,
    ),
    child: Padding(
      padding: pill
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
          : const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: iconColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: pill ? 14 : 12.5,
                color: pill ? AppColors.text : AppColors.textSecondary,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Ploché záložky s měděným podtržením; všechny původní volby zůstávají.
class _TabStrip extends StatelessWidget {
  const _TabStrip({required this.selected, required this.onSelected});

  final _Tab selected;
  final ValueChanged<_Tab> onSelected;

  static const _items = [
    (_Tab.recipe, 'Suroviny'),
    (_Tab.steps, 'Postup'),
    (_Tab.notes, 'Poznámky'),
    (_Tab.gallery, 'Galerie'),
  ];

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (tab, label) in _items)
        Expanded(
          child: Semantics(
            button: true,
            selected: tab == selected,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onSelected(tab),
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  constraints: const BoxConstraints(minHeight: 46),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: tab == selected ? AppColors.accentTint : null,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: tab == selected
                          ? AppColors.copper
                          : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: tab == selected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: tab == selected
                          ? AppColors.copperGold
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Pevné hlavní tlačítko nad systémovou navigací.
class _CookBar extends StatelessWidget {
  const _CookBar({required this.onPressed, required this.onShopping});
  final VoidCallback? onShopping;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.background,
      border: Border(top: BorderSide(color: AppColors.outlineSoft)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 9),
        child: Row(
          children: [
            if (onShopping != null) ...[
              IconButton(
                key: const Key('quick-shopping'),
                tooltip: 'Vybrat suroviny k nákupu',
                onPressed: onShopping,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.cardRaised,
                  foregroundColor: AppColors.copperGold,
                  minimumSize: const Size(54, 54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 24),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: FilledButton.icon(
                key: const Key('start-cooking'),
                onPressed: onPressed,
                icon: const Icon(Icons.soup_kitchen_outlined, size: 21),
                label: const Text('Vaříme spolu'),
                style: FilledButton.styleFrom(
                  foregroundColor: AppColors.onAccent,
                  backgroundColor: AppColors.copper,
                  minimumSize: const Size(0, 54),
                  textStyle: const TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(19),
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
