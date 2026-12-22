import 'dart:async';

import '../../core/material.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/app_colors.dart';
import '../../core/widgets.dart';
import 'hinkulin_clip_store.dart';
import 'hinkulin_clips.dart';
import 'hinkulin_logic.dart';
import 'hinkulin_player.dart';
import 'hinkulin_remote_manifest.dart';
import 'hinkulin_settings.dart';

/// Nastavení maskota Hinkulína.
class HinkulinSettingsScreen extends ConsumerWidget {
  const HinkulinSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(hinkulinSettingsProvider);
    final aiOn = ref.watch(aiEnabledProvider);
    final notifier = ref.read(hinkulinSettingsProvider.notifier);
    void set(HinkulinSettings next) => notifier.update(next);
    const divider = Divider(height: 1, indent: 16, endIndent: 16);

    return Scaffold(
      appBar: AppBar(title: const Text('Hinkulín')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (s.visible)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  HinkulinPlayer(
                    key: ValueKey(s.portrait),
                    clip: 'greeting',
                    size: 90,
                    animate: s.moves,
                    portrait: s.portrait,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.portrait ? '3D portrét' : 'Kreslený Hinkulín',
                          style: const TextStyle(
                            fontFamily: 'NotoSerifHome',
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          s.portrait
                              ? 'Pózy při vaření a krátké reakce.'
                              : 'Původní animace a všechny vtípky.',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          HkCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Režim',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                const SizedBox(height: 8),
                SegmentedButton<HinkulinMode>(
                  segments: [
                    for (final m in HinkulinMode.values)
                      ButtonSegment(value: m, label: Text(m.label)),
                  ],
                  selected: {s.mode},
                  onSelectionChanged: (v) =>
                      set(s.copyWith(mode: v.first, clearHidden: true)),
                ),
                const SizedBox(height: 8),
                Text(switch (s.mode) {
                  HinkulinMode.active => 'Sám od sebe radí a vtipkuje.',
                  HinkulinMode.quiet =>
                    'Je vidět a hýbe se, ale mluví jen, když na něj ťukneš.',
                  HinkulinMode.off => 'Nikde se neukazuje.',
                }, style: const TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          HkCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  enabled: s.talks,
                  title: const Text('Jak často mluví'),
                  subtitle: Text(s.chatter.label),
                  trailing: DropdownButton<HinkulinChatter>(
                    value: s.chatter,
                    underline: const SizedBox.shrink(),
                    onChanged: s.talks
                        ? (v) => v == null ? null : set(s.copyWith(chatter: v))
                        : null,
                    items: [
                      for (final c in HinkulinChatter.values)
                        DropdownMenuItem(value: c, child: Text(c.label)),
                    ],
                  ),
                ),
                divider,
                SwitchListTile(
                  title: const Text('Vtípky'),
                  subtitle: const Text('Občas přidá vtip mezi rady.'),
                  value: s.jokes,
                  onChanged: s.visible
                      ? (v) => set(s.copyWith(jokes: v))
                      : null,
                ),
                divider,
                SwitchListTile(
                  title: const Text('Animace'),
                  subtitle: const Text(
                    'Mává, krájí, míchá, ochutnává a dělá vtípky. Vypni pro úsporu baterie.',
                  ),
                  value: s.motion,
                  onChanged: s.visible
                      ? (v) => set(s.copyWith(motion: v))
                      : null,
                ),
                divider,
                SwitchListTile(
                  title: const Text('3D portrét Hinkulína'),
                  subtitle: const Text(
                    'Vypnutím zvolíš kreslené animace v celé kuchařce. '
                    'Ty se jednou stáhnou a pak fungují i bez internetu.',
                  ),
                  value: s.portrait,
                  onChanged: s.visible
                      ? (v) async {
                          if (v) {
                            set(s.copyWith(portrait: true));
                            return;
                          }
                          if (await downloadCartoonHinkulin(context)) {
                            set(s.copyWith(portrait: false));
                          }
                        }
                      : null,
                ),
                divider,
                SwitchListTile(
                  title: const Text('Hlas'),
                  subtitle: const Text(
                    'Hlas Jan: hlášky při vaření, tipy, vtipy a doporučení. Odpovědi AI jen píše.',
                  ),
                  value: s.voice,
                  onChanged: s.visible
                      ? (v) => set(s.copyWith(voice: v))
                      : null,
                ),
                divider,
                SwitchListTile(
                  title: const Text('Odpovídat přes AI'),
                  subtitle: Text(
                    aiOn
                        ? 'Ťuknutím se Hinkulína můžeš na cokoli zeptat.'
                        : 'AI funkce v aplikaci jsou vypnuté – Hinkulín '
                              'umí jen základní rady.',
                  ),
                  value: s.useAi,
                  onChanged: s.visible
                      ? (v) => set(s.copyWith(useAi: v))
                      : null,
                ),
              ],
            ),
          ),
          if (s.visible) ...[
            const SizedBox(height: 12),
            const HinkulinGallery(),
          ],
          const SizedBox(height: 12),
          const Text(
            'Hinkulín nikdy sám nemění recepty, časy ani teploty. Návrh úpravy '
            'od AI se uloží jen po tvém potvrzení.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Náhled všech animací z balíčku – ťuknutím se přehraje.
class HinkulinGallery extends ConsumerStatefulWidget {
  const HinkulinGallery({super.key});

  @override
  ConsumerState<HinkulinGallery> createState() => _HinkulinGalleryState();
}

class _HinkulinGalleryState extends ConsumerState<HinkulinGallery> {
  String _clip = 'greeting';
  int _take = 0;

  static const _groups = {
    HinkulinClipCategory.basic: 'Základní',
    HinkulinClipCategory.cooking: 'Při vaření',
    HinkulinClipCategory.humor: 'Vtípky',
  };

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(hinkulinSettingsProvider);
    final clip = hinkulinClipById[_clip]!;
    return HkCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          HinkulinPlayer(
            clip: _clip,
            take: _take,
            size: 200,
            backdrop: AppColors.card,
            animate: s.moves,
            portrait: s.portrait,
            onFinish: () {},
          ),
          if (s.portrait)
            const Text(
              'Ukázka pózy ve 3D',
              style: TextStyle(color: AppColors.copperGold),
            ),
          Text(
            clip.name,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          Text(
            clip.use,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          for (final group in _groups.entries) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  group.value,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in hinkulinClips)
                  if (c.category == group.key)
                    ChoiceChip(
                      label: Text(c.name),
                      selected: c.id == _clip,
                      onSelected: (_) => setState(() {
                        _clip = c.id;
                        _take++;
                      }),
                    ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Stáhne kreslené animace před přepnutím stylu. Ukáže průběh; když se
/// stažení nepovede, nechá 3D Hinkulína a vrátí false.
Future<bool> downloadCartoonHinkulin(BuildContext context) async {
  final store = HinkulinPlayer.store;
  // Na webu (a v testech s vlastním zdrojem) se animace načítají průběžně.
  if (kIsWeb || store is! HinkulinClips || !store.remoteEnabled) return true;
  final remote = store.remote;
  if (await remote.hasAll()) return true;
  if (!context.mounted) return false;
  final progress = ValueNotifier<double>(0);
  final mb = (hinkulinRemoteTotalBytes / 1000000).toStringAsFixed(1);
  final done = remote.prefetchAll(onProgress: (p) => progress.value = p);
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Stahuji kresleného Hinkulína'),
          content: ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (_, value, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '44 animací, $mb MB. Stačí jednou, pak fungují i offline.',
                ),
                const SizedBox(height: 16),
                LinearProgressIndicator(value: value),
                const SizedBox(height: 8),
                Text('${(value * 100).round()} %'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  final ok = await done;
  progress.dispose();
  if (!context.mounted) return ok;
  Navigator.of(context, rootNavigator: true).pop();
  if (!ok) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Kreslené animace se nepodařilo stáhnout. Zkus to znovu s internetem, '
          'zatím zůstává 3D Hinkulín.',
        ),
      ),
    );
  }
  return ok;
}
