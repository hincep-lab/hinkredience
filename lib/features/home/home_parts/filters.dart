part of '../home_screen.dart';

/// Skupiny filtrů na hlavní obrazovce.
enum _FilterSection {
  prep('Spotřebič', Icons.soup_kitchen_outlined),
  time('Čas', Icons.schedule_rounded),
  occasion('Příležitost', Icons.star_outline_rounded),
  cuisine('Kuchyně', Icons.public_rounded);

  const _FilterSection(this.label, this.icon);

  final String label;
  final IconData icon;

  String get title => switch (this) {
    prep => 'Spotřebič',
    time => 'Podle času',
    occasion => 'Podle příležitosti',
    cuisine => 'Světová kuchyně',
  };

  int count(RecipeFilters f) => switch (this) {
    prep => f.prep.length,
    time => f.times.length,
    occasion => f.occasions.length,
    cuisine => f.cuisines.length,
  };
}

/// Jedna klidná řada: čtyři tlačítka, volby se otevřou ve spodním panelu.
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.hasCuisines,
    required this.onOpen,
  });

  final RecipeFilters filters;
  final bool hasCuisines;
  final ValueChanged<_FilterSection> onOpen;

  @override
  Widget build(BuildContext context) {
    final sections = [
      for (final s in _FilterSection.values)
        if (s != _FilterSection.cuisine || hasCuisines) s,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      child: Row(
        children: [
          for (final (i, s) in sections.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _FilterButton(
                section: s,
                count: s.count(filters),
                onTap: () => onOpen(s),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.section,
    required this.count,
    required this.onTap,
  });

  final _FilterSection section;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    final fg = active ? AppColors.copperGold : AppColors.text;
    return Semantics(
      button: true,
      label: active ? '${section.title}, vybráno $count' : section.title,
      excludeSemantics: true,
      child: Material(
        color: active ? AppColors.accentTint : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.m),
        child: InkWell(
          key: Key('filter-open-${section.name}'),
          borderRadius: BorderRadius.circular(AppRadius.m),
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            section.icon,
                            size: 15,
                            color: active
                                ? AppColors.copperGold
                                : AppColors.copper,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            section.label,
                            maxLines: 1,
                            style: TextStyle(
                              color: fg,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (active) const SizedBox(width: 12),
                        ],
                      ),
                    ),
                  ),
                ),
                if (active)
                  Positioned(
                    top: 3,
                    right: 3,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      height: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.copper,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          color: AppColors.onAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Spodní panel s volbami jedné skupiny filtrů. Výběr se projeví hned.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.section,
    required this.cuisines,
    required this.read,
    required this.onTogglePrep,
    required this.onToggleTime,
    required this.onTimeMode,
    required this.onToggleOccasion,
    required this.onToggleCuisine,
  });

  final _FilterSection section;
  final List<String> cuisines;
  final RecipeFilters Function() read;
  final ValueChanged<PrepMethod> onTogglePrep;
  final ValueChanged<TimeFilter> onToggleTime;
  final ValueChanged<TimeMode> onTimeMode;
  final ValueChanged<String> onToggleOccasion;
  final ValueChanged<String> onToggleCuisine;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  void _then(VoidCallback change) {
    change();
    setState(() {});
  }

  List<Widget> _options(RecipeFilters f) => switch (widget.section) {
    _FilterSection.prep => [
      for (final p in PrepMethod.values)
        FilterPill(
          key: Key('prep-${p.name}'),
          iconAsset: p.iconAsset,
          icon: p.icon,
          label: p.label,
          selected: f.prep.contains(p),
          onTap: () => _then(() => widget.onTogglePrep(p)),
        ),
    ],
    _FilterSection.time => [
      for (final t in TimeFilter.values)
        FilterPill(
          key: Key('time-${t.name}'),
          label: t.label,
          selected: f.times.contains(t),
          onTap: () => _then(() => widget.onToggleTime(t)),
        ),
    ],
    _FilterSection.occasion => [
      for (final o in occasionTags)
        FilterPill(
          label: o,
          selected: f.occasions.contains(o),
          onTap: () => _then(() => widget.onToggleOccasion(o)),
        ),
    ],
    _FilterSection.cuisine => [
      for (final c in widget.cuisines)
        FilterPill(
          key: Key('cuisine-$c'),
          label: c.replaceAll(RegExp(r'\s+kuchyně$'), ''),
          selected: f.cuisines.contains(c),
          onTap: () => _then(() => widget.onToggleCuisine(c)),
        ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final f = widget.read();
    final section = widget.section;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(section.icon, size: 22, color: AppColors.copper),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    section.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            if (section == _FilterSection.time) ...[
              const SizedBox(height: 14),
              // Na úzkém telefonu se přepínač zmenší, nepřeteče.
              Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _TimeModeSwitch(
                    mode: f.timeMode,
                    onChanged: (m) => _then(() => widget.onTimeMode(m)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: _options(f)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('filter-done'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Hotovo'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Řada filtrů s nadpisem. Tlačítka se posouvají vodorovně; pravý okraj
/// mizí do ztracena, aby bylo vidět, že řada pokračuje.
class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 16, 6),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.copper),
              const SizedBox(width: 7),
              Text(
                title,
                maxLines: 1,
                style: const TextStyle(fontSize: 14.5, color: AppColors.text),
              ),
            ],
          ),
        ),
        _EdgeFade(
          child: SizedBox(
            height: 40,
            child: ListView.separated(
              key: PageStorageKey('home-filter-row-$title'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(left: 16, right: 28),
              itemCount: children.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) => children[index],
            ),
          ),
        ),
      ],
    );
  }
}

/// Jemné ztmavení pravého okraje vodorovné řady.
class _EdgeFade extends StatelessWidget {
  const _EdgeFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0, 0.93, 1],
      ).createShader(rect),
      child: child,
    );
  }
}

/// Přepínač „Celkový čas | Aktivní práce“.
class _TimeModeSwitch extends StatelessWidget {
  const _TimeModeSwitch({required this.mode, required this.onChanged});

  final TimeMode mode;
  final ValueChanged<TimeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.cardRaised,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final m in TimeMode.values)
            Semantics(
              button: true,
              selected: m == mode,
              child: InkWell(
                key: Key('time-mode-${m.name}'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => onChanged(m),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: m == mode ? AppColors.copper : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    m.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: m == mode
                          ? AppColors.onAccent
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Zvolené filtry – každý jde jedním klepnutím odebrat – a „Vymazat vše“.
class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters({required this.chips, required this.onClearAll});

  final List<(String, VoidCallback)> chips;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Aktivní filtry: ${chips.length}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                key: const Key('clear-all-filters'),
                onPressed: onClearAll,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                label: const Text('Vymazat vše'),
                style: TextButton.styleFrom(foregroundColor: AppColors.copper),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (label, onRemove) in chips)
                Semantics(
                  button: true,
                  label: 'Odebrat filtr $label',
                  excludeSemantics: true,
                  child: Material(
                    color: AppColors.copper,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      key: Key('remove-filter-$label'),
                      customBorder: const StadiumBorder(),
                      onTap: onRemove,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 36),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: Colors.black,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kategorie jako filtr (při aktivním filtrování místo mřížky karet).
class _GroupPills extends StatelessWidget {
  const _GroupPills({required this.selected, required this.onToggle});

  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: _FilterRow(
        icon: Icons.grid_view_rounded,
        title: 'Kategorie',
        children: [
          for (final g in recipeGroups)
            FilterPill(
              key: Key('group-${g.id}'),
              iconAsset: g.iconAsset,
              label: g.label,
              selected: selected.contains(g.id),
              onTap: () => onToggle(g.id),
            ),
        ],
      ),
    );
  }
}

/// Prázdný výsledek: vysvětlí, proč nic nevyhovuje, a ukáže recepty, kterým
/// chybí splnit jen jedna podmínka.
class _NoResults extends StatelessWidget {
  const _NoResults({required this.misses, required this.timeMode});

  final List<(Recipe, String)> misses;
  final TimeMode timeMode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Všem zvoleným podmínkám neodpovídá žádný recept. Recept bez '
            'uvedeného času se do časových filtrů nezapočítá.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          if (misses.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Téměř vyhovují',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 6),
            for (final (recipe, reason) in misses)
              ListTile(
                key: Key('near-miss-${recipe.id}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.copper,
                ),
                title: Text(recipe.title),
                subtitle: Text(
                  'Nevyhovuje: $reason',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                onTap: () => context.push(Routes.recipe(recipe.id)),
              ),
          ],
        ],
      ),
    );
  }
}
