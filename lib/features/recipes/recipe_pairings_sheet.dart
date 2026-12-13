import '../../core/app_colors.dart';
import '../../core/material.dart';
import '../../core/recipe_pairings.dart';

Future<String?> showRecipePairingsSheet(
  BuildContext context,
  List<RecipePairing> pairings,
) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.67,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Text(
              'Hodí se k tomu',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (pairings.isEmpty)
              const Text('Další přílohu ani dip k tomuhle receptu nenavrhuju.'),
            for (final (kind, label) in [
              (PairingKind.side, 'Přílohy'),
              (PairingKind.dip, 'Dipy a omáčky'),
            ])
              if (pairings.any((p) => p.kind == kind)) ...[
                const SizedBox(height: 14),
                Text(label, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                for (final pairing in pairings.where((p) => p.kind == kind))
                  ListTile(
                    key: ValueKey(
                      'recipe-pairing-${pairing.recipeId ?? pairing.title}',
                    ),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      kind == PairingKind.side
                          ? Icons.rice_bowl_outlined
                          : Icons.water_drop_outlined,
                      color: AppColors.copperGold,
                    ),
                    title: Text(pairing.title),
                    subtitle: Text(
                      pairing.recipeId == null
                          ? '${pairing.reason}\nTip · není uložený v kuchařce'
                          : pairing.reason,
                    ),
                    trailing: pairing.recipeId == null
                        ? null
                        : const Icon(Icons.chevron_right_rounded),
                    onTap: pairing.recipeId == null
                        ? null
                        : () => Navigator.of(context).pop(pairing.recipeId),
                  ),
              ],
          ],
        ),
      ),
    ),
  );
}
