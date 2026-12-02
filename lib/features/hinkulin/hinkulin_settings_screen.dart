import '../../core/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/app_colors.dart';
import '../../core/widgets.dart';
import 'hinkulin_logic.dart';
import 'hinkulin_settings.dart';
import 'hinkulin_widgets.dart';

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
          Center(
            child: HinkulinFigure(
              pose: s.visible ? HinkulinPose.wave : HinkulinPose.idle,
              size: 150,
              animate: s.moves,
            ),
          ),
          const SizedBox(height: 12),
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
                    'Dýchá, mává, poskakuje a přemýšlí. Vypni pro úsporu baterie.',
                  ),
                  value: s.motion,
                  onChanged: s.visible
                      ? (v) => set(s.copyWith(motion: v))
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
