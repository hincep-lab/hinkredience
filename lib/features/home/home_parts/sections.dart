part of '../home_screen.dart';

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
