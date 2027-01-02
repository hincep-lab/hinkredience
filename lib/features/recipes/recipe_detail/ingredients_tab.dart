part of '../recipe_detail_screen.dart';

class _IngredientsTab extends StatelessWidget {
  const _IngredientsTab({
    required this.recipe,
    required this.servings,
    required this.useAlt,
    required this.onVariant,
    required this.checked,
    required this.onServings,
    required this.onToggle,
    required this.onShopping,
    required this.onActual,
  });

  final Recipe recipe;

  /// Počet v hlavní jednotce receptu (porce/kusy); přepočet surovin.
  final double servings;

  /// Zobrazit a měnit výnos ve druhé variantě (kusy, litry…).
  final bool useAlt;
  final ValueChanged<bool> onVariant;
  final Set<String> checked;
  final ValueChanged<double> onServings;
  final ValueChanged<String> onToggle;
  final VoidCallback onShopping;

  /// Klepnutí na množství: „mám jí jinak“ → přepočet celého receptu.
  final ValueChanged<Ingredient> onActual;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scaled = (servings - recipe.servings).abs() > 1e-9;
    // Zobrazená varianta: hlavní (porce/kusy), nebo druhá (kusy, litry…).
    final unit = useAlt
        ? YieldUnit.normalizeVariant(recipe.altYieldUnit)!
        : YieldUnit.normalize(recipe.yieldUnit);
    final ratio = useAlt ? recipe.altYield! / recipe.servings : 1.0;
    final shown = servings * ratio;
    final baseShown = recipe.servings * ratio;
    final step = YieldUnit.step(unit);
    void setShown(double value) => onServings(value / ratio);
    final noun = YieldUnit.noun(unit);
    final time = recipe.timeBreakdown;
    final annotations = [
      for (final item in recipe.ingredients)
        _ingredientAnnotation(
          item.noteLabel(fromServings: recipe.servings, toServings: servings),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!recipe.isMarinade && recipe.hasAltYield)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(yieldLabel(recipe.servings, recipe.yieldUnit)),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(
                    yieldLabel(recipe.altYield!, recipe.altYieldUnit!),
                  ),
                ),
              ],
              selected: {useAlt},
              onSelectionChanged: (selection) => onVariant(selection.first),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: AppColors.copper,
                selectedForegroundColor: AppColors.onAccent,
                side: const BorderSide(color: AppColors.outline),
              ),
            ),
          ),
        if (recipe.isMarinade) ...[
          Row(
            children: [
              Expanded(
                child: Text('Suroviny', style: theme.textTheme.titleMedium),
              ),
              OutlinedButton.icon(
                key: const ValueKey('marinade-amount'),
                icon: const Icon(Icons.scale_outlined),
                label: Text(recipe.amountLabel(servings)),
                onPressed: () async {
                  final value = await askMarinadeAmount(
                    context,
                    recipe,
                    servings,
                  );
                  if (value != null && context.mounted) onServings(value);
                },
              ),
            ],
          ),
          Text(
            recipe.marinadeBaseKg != null
                ? 'Zadej skutečnou hmotnost masa. Původní dávka: ${recipe.yieldText}.'
                : 'Jedna dávka podle receptu. Referenční váhu můžeš doplnit v úpravě.',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
            ),
          ),
        ] else
          Row(
            children: [
              Expanded(
                child: Text(
                  'Suroviny (${yieldLabel(roundForDisplay(shown), unit)})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.copper),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Méně $noun',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.remove_rounded),
                      onPressed: shown > step + 1e-9
                          ? () => setShown(_stepDown(shown, step))
                          : null,
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 26),
                      child: Text(
                        formatQuantity(roundForDisplay(shown)),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Více $noun',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add_rounded),
                      onPressed: shown < 999 * step
                          ? () => setShown(_stepUp(shown, step))
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        if (scaled && !recipe.isMarinade)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Původní recept: ${yieldLabel(roundForDisplay(baseShown), unit)}. '
              'Množství jsou zaokrouhlená, aby šla odměřit.',
              style: const TextStyle(
                color: AppColors.copperGold,
                fontSize: 12.5,
              ),
            ),
          ),
        if (recipe.ingredients.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Recept zatím nemá suroviny.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        for (final (index, item) in recipe.ingredients.indexed) ...[
          if (annotations[index].heading case final heading?
              when index == 0 ||
                  annotations[index - 1].heading?.toLowerCase() !=
                      heading.toLowerCase())
            Padding(
              padding: const EdgeInsets.only(top: 11, bottom: 3),
              child: Text(
                heading,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          InkWell(
            onTap: () => onToggle(item.id),
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Row(
                children: [
                  SizedBox(
                    width: 82,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: InkWell(
                        onTap: item.quantity == null
                            ? null
                            : () => onActual(item),
                        borderRadius: BorderRadius.circular(8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: 44,
                            minWidth: 48,
                          ),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: 1,
                            child: Text(
                              item.amountLabel(
                                fromServings: recipe.servings,
                                toServings: servings,
                              ),
                              style: TextStyle(
                                color: checked.contains(item.id)
                                    ? AppColors.textSecondary
                                    : AppColors.text,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                decoration: item.quantity == null
                                    ? null
                                    : TextDecoration.underline,
                                decorationStyle: TextDecorationStyle.dotted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.nameLabel(
                              fromServings: recipe.servings,
                              toServings: servings,
                            ),
                            style: TextStyle(
                              fontSize: 15.5,
                              color: checked.contains(item.id)
                                  ? AppColors.textSecondary
                                  : AppColors.text,
                              decoration: checked.contains(item.id)
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          if (annotations[index].detail.isNotEmpty)
                            Text(
                              annotations[index].detail,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Checkbox(
                    value: checked.contains(item.id),
                    onChanged: (_) => onToggle(item.id),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: AppColors.outlineSoft),
        ],
        if (recipe.ingredients.isNotEmpty) ...[
          const SizedBox(height: 4),
          const Text(
            'Nevážíš předem? Klepni na množství a zadej, kolik suroviny '
            'máš – zbytek se přepočítá.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
          ),
          Theme(
            data: theme.copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Poměry surovin'),
              children: [RatioList(recipe: recipe)],
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: onShopping,
            icon: const Icon(Icons.add_shopping_cart_rounded),
            label: const Text('Přidat do nákupního seznamu'),
          ),
        ],
        const SizedBox(height: 16),
        Text('Čas', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (time.total > 0)
          _TimeSummary(time: time)
        else
          const Text(
            'Čas neuveden',
            key: Key('time-unknown'),
            style: TextStyle(color: AppColors.textSecondary),
          ),
        if (recipe.temperatures.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Teploty', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _Chips(values: recipe.temperatures, icon: Icons.thermostat_rounded),
        ],
        if (recipe.equipment.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Vybavení', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _Chips(values: recipe.equipment, icon: Icons.countertops_rounded),
        ],
        _EquipmentFitSection(recipe: recipe),
        const SizedBox(height: 16),
        _TagsSection(recipe: recipe),
      ],
    );
  }
}

/// Štítky receptu (způsob přípravy, příležitosti, vlastní) s rychlou úpravou.
/// Jak recept využije vlastní vybavení (Více → Kuchyně a chutě) a co
/// případně chybí. Bez uloženého vybavení se nic neukazuje.
class _EquipmentFitSection extends ConsumerWidget {
  const _EquipmentFitSection({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(tasteProfileProvider);
    final fit = equipmentFit(recipe, profile.appliances);
    if (fit.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        key: const Key('equipment-fit'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Na tvém vybavení', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final missing in fit.missing)
            _FitLine(
              icon: Icons.report_gmailerrorred_rounded,
              color: AppColors.danger,
              text: 'Chybí: $missing',
            ),
          for (final tip in fit.tips)
            _FitLine(
              icon: Icons.check_circle_outline_rounded,
              color: AppColors.copperGold,
              text: tip.text,
            ),
        ],
      ),
    );
  }
}

class _FitLine extends StatelessWidget {
  const _FitLine({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
      ],
    ),
  );
}

class _TagsSection extends ConsumerWidget {
  const _TagsSection({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final saved = savedPrepMethods(recipe);
    final prep = saved.isNotEmpty ? saved : inferPrepMethods(recipe);
    final other = [
      for (final t in recipe.tags)
        if (PrepMethod.fromTag(t) == null) t,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Štítky', style: theme.textTheme.titleMedium)),
            TextButton.icon(
              key: const Key('edit-tags'),
              onPressed: () => showRecipeTagsSheet(context, ref, recipe),
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: const Text('Upravit'),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in prep)
              Chip(
                avatar: m.iconAsset != null
                    ? ImageIcon(
                        AssetImage(m.iconAsset!),
                        size: 18,
                        color: AppColors.copperGold,
                      )
                    : Icon(m.icon, size: 18, color: AppColors.copperGold),
                label: Text(saved.isEmpty ? '${m.label} (odhad)' : m.label),
              ),
            for (final t in other)
              Chip(
                avatar: Icon(
                  isCuisineTag(t) ? Icons.public_rounded : Icons.sell_outlined,
                  size: 18,
                  color: AppColors.copperGold,
                ),
                label: Text(t),
              ),
            if (prep.isEmpty && other.isEmpty)
              const Text(
                'Zatím bez štítků.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
          ],
        ),
      ],
    );
  }
}

/// Rozpad času receptu: aktivní příprava, vaření, čekání a skutečný celek.
class _TimeSummary extends StatelessWidget {
  const _TimeSummary({required this.time});

  final TimeBreakdown time;

  @override
  Widget build(BuildContext context) {
    final parts = [
      if (time.active > 0) ('Aktivní příprava', time.active),
      if (time.cook > 0) ('Vaření / pečení', time.cook),
      if (time.passive > 0) ('Čekání', time.passive),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (parts.isNotEmpty)
          Row(
            children: [
              for (final (index, part) in parts.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(
                  child: _InfoBox(
                    label: part.$1,
                    value: formatMinutes(part.$2),
                  ),
                ),
              ],
            ],
          ),
        if (parts.isNotEmpty) const SizedBox(height: 8),
        HkCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          radius: 14,
          child: Row(
            children: [
              const Icon(Icons.schedule_rounded, color: AppColors.copperGold),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Celkem',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              Text(
                formatMinutes(time.total),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ],
          ),
        ),
        if (time.passive > 0 || time.overlap > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              [
                if (time.passive > 0)
                  'Čekání zahrnuje kynutí, marinování, chlazení a odpočinek.',
                if (time.overlap > 0)
                  'Souběžné kroky (${formatMinutes(time.overlap)}) se '
                      'nezapočítávají dvakrát.',
              ].join(' '),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ),
      ],
    );
  }
}

class _InfoBox extends StatelessWidget {
  const _InfoBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return HkCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      radius: 14,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.values, required this.icon});

  final List<String> values;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in values)
          Chip(
            avatar: Icon(icon, size: 18, color: AppColors.copperGold),
            label: Text(value),
          ),
      ],
    );
  }
}
