part of '../recipe_detail_screen.dart';

class _StepsTab extends StatelessWidget {
  const _StepsTab({
    required this.recipe,
    required this.servings,
    required this.done,
    required this.onToggle,
  });

  final Recipe recipe;

  /// Zvolený počet porcí/kusů – množství u kroků se přepočítají.
  final double servings;
  final Set<String> done;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    if (recipe.steps.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Recept zatím nemá popsaný postup.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text(
            'Hotový krok odškrtni klepnutím.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
          ),
        ),
        for (var i = 0; i < recipe.steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: HkCard(
              onTap: () => onToggle(recipe.steps[i].id),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    label: done.contains(recipe.steps[i].id)
                        ? 'Krok ${i + 1} hotový'
                        : 'Krok ${i + 1}',
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: done.contains(recipe.steps[i].id)
                            ? null
                            : AppColors.copperGradient,
                        color: done.contains(recipe.steps[i].id)
                            ? AppColors.backgroundSecondary
                            : null,
                        shape: BoxShape.circle,
                      ),
                      child: StatusMark(
                        selected: done.contains(recipe.steps[i].id),
                        child: done.contains(recipe.steps[i].id)
                            ? const Icon(
                                Icons.check_rounded,
                                size: 20,
                                color: AppColors.success,
                              )
                            : Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  color: AppColors.onAccent,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          // Množství v textu kroku podle zvolených porcí.
                          recipe.scaledStep(
                            recipe.steps[i].instruction,
                            servings,
                          ),
                          style: TextStyle(
                            fontSize: 15.5,
                            height: 1.45,
                            color: done.contains(recipe.steps[i].id)
                                ? AppColors.textSecondary
                                : null,
                            decoration: done.contains(recipe.steps[i].id)
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        if (recipe.steps[i].temperatureC != null ||
                            recipe.steps[i].durationMinutes != null) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 14,
                            children: [
                              if (recipe.steps[i].temperatureC != null)
                                _Meta(
                                  icon: Icons.thermostat_rounded,
                                  text:
                                      '${formatQuantity(recipe.steps[i].temperatureC!)} °C',
                                ),
                              if (recipe.steps[i].durationMinutes != null)
                                _Meta(
                                  icon: Icons.timer_outlined,
                                  text: formatMinutes(
                                    recipe.steps[i].durationMinutes!,
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (stepIngredients(recipe.steps[i], recipe.ingredients)
                            case final used when used.isNotEmpty)
                          _StepIngredients(
                            items: used,
                            recipe: recipe,
                            servings: servings,
                            done: done.contains(recipe.steps[i].id),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Suroviny jednoho kroku s množstvím pro zvolený počet porcí.
class _StepIngredients extends StatelessWidget {
  const _StepIngredients({
    required this.items,
    required this.recipe,
    required this.servings,
    required this.done,
  });

  final List<Ingredient> items;
  final Recipe recipe;
  final double servings;
  final bool done;

  @override
  Widget build(BuildContext context) {
    // Stejný název víckrát (sůl do těsta / do vody) → rozliší poznámka.
    final names = <String, int>{};
    for (final item in recipe.ingredients) {
      final key = foldText(item.name.trim());
      names[key] = (names[key] ?? 0) + 1;
    }
    final color = done ? AppColors.textSecondary : null;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: AppColors.backgroundSecondary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: item.name),
                          if ((names[foldText(item.name.trim())] ?? 0) > 1 &&
                              item.note.trim().isNotEmpty)
                            TextSpan(
                              text: ' · ${item.note.trim()}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                      style: TextStyle(fontSize: 14.5, color: color),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    item.amountLabel(
                      fromServings: recipe.servings,
                      toServings: servings,
                    ),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: color ?? AppColors.copperGold,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _NotesTab extends ConsumerWidget {
  const _NotesTab({required this.recipe, required this.servings});

  final Recipe recipe;

  /// Právě zvolená výtěžnost – rozsahy množství v poznámkách se jí přizpůsobí.
  final double servings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final versions = ref.watch(recipeVersionsProvider(recipe.id));
    final notes = recipeLinkFreeNotes(recipe.notes);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Hodnocení', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        StarRating(
          value: recipe.rating,
          size: 30,
          onChanged: recipe.isDeleted
              ? null
              : (value) async {
                  final repository = await ref.read(
                    recipeRepositoryProvider.future,
                  );
                  await repository.setRating(recipe.id, value);
                },
        ),
        const SizedBox(height: 16),
        Text('Poznámky', style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(
          notes.isEmpty
              ? 'Zatím bez poznámek.'
              : recipe.isMarinade
              ? notes
              : scaleRangesInText(
                  notes,
                  scaleFactor(recipe.servings, servings),
                  requireUnit: true,
                ),
          style: TextStyle(
            height: 1.45,
            color: notes.isEmpty ? AppColors.textSecondary : AppColors.text,
          ),
        ),
        if (recipe.sourceUrl != null && recipe.sourceUrl!.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Zdroj', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          SelectableText(
            recipe.sourceUrl!,
            style: const TextStyle(color: AppColors.copperGold),
          ),
        ],
        const SizedBox(height: 16),
        Text('Historie', style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(
          [
            'Vytvořeno ${formatDate(recipe.createdAt)}',
            'Naposledy upraveno ${formatDate(recipe.updatedAt)}',
            if (recipe.lastCookedAt != null)
              'Naposledy vařeno ${formatDate(recipe.lastCookedAt!)}',
          ].join('\n'),
          style: const TextStyle(color: AppColors.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 10),
        versions.when(
          loading: () => const SizedBox.shrink(),
          error: (error, stack) => const SizedBox.shrink(),
          data: (list) => Column(
            children: [
              for (final version in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: HkCard(
                    radius: 14,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Verze ${version.versionNumber}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.copperGold,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            version.changeSummary.isEmpty
                                ? 'Úprava receptu'
                                : version.changeSummary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatDate(version.createdAt),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Dotaz na upřesnění před návrhem vylepšení. Vrací text (i prázdný),
/// nebo `null` při zrušení.
class _ImproveDialog extends StatefulWidget {
  const _ImproveDialog({required this.withWeb});

  final bool withWeb;

  @override
  State<_ImproveDialog> createState() => _ImproveDialogState();
}

class _ImproveDialogState extends State<_ImproveDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.withWeb ? 'Najdi lepší postup' : 'Vylepšit s AI'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.withWeb
                ? 'AI porovná recept s recepty na internetu a navrhne '
                      'konkrétní změny. Původní recept zůstane zachován.'
                : 'AI navrhne úpravy podle tvého vybavení a chutí. '
                      'Původní recept zůstane zachován.',
            style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Na co se zaměřit? (nepovinné)',
              hintText: 'např. šťavnatější maso, kratší příprava',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Zrušit'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Navrhnout'),
        ),
      ],
    );
  }
}

/// Další hodnota po krocích (z 55 ks → 56, z 0,6 l → 0,75 l).
double _stepUp(double value, double step) {
  final next = (value / step).floor() * step + step;
  return next - value < 1e-9 ? next + step : next;
}

/// Předchozí hodnota po krocích (z 56 ks → 55, z 0,6 l → 0,5 l).
double _stepDown(double value, double step) {
  final prev = (value / step).ceil() * step - step;
  return value - prev < 1e-9 ? prev - step : prev;
}

/// Zaokrouhlení výnosu pro zobrazení (55,000001 → 55).
double roundForDisplay(double value) => (value * 100).round() / 100;
