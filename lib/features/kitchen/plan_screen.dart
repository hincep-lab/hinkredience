import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/default_servings.dart';
import '../../app/kitchen_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/app_theme.dart';
import '../../core/kitchen_math.dart';
import '../../core/material.dart';
import '../../core/widgets.dart';
import '../../data/kitchen_docs.dart';
import '../../data/recipe.dart';
import 'recipe_picker.dart';
import 'add_to_shopping_sheet.dart';
import 'shopping_screen.dart';
import 'serving_time.dart';
import 'wishes.dart';

const _dayNames = ['Po', 'Út', 'St', 'Čt', 'Pá', 'So', 'Ne'];

/// Týdenní plán vaření: snídaně, obědy a večeře. V rodině společný.
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  late DateTime _monday = weekStart(DateTime.now());

  void _moveWeek(int weeks) => setState(
    () => _monday = DateTime(
      _monday.year,
      _monday.month,
      _monday.day + 7 * weeks,
    ),
  );

  Future<void> _addMeal(DateTime day, String mealType) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.menu_book_rounded),
              title: const Text('Recept z kuchařky'),
              onTap: () => Navigator.of(context).pop('recipe'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_note_rounded),
              title: const Text('Vlastní jídlo (jen název)'),
              onTap: () => Navigator.of(context).pop('text'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    final docs = await ref.read(docsRepositoryProvider.future);
    if (choice == 'recipe') {
      if (!mounted) return;
      final recipe = await pickRecipe(context, title: MealType.label(mealType));
      if (recipe == null) return;
      await docs.saveMeal(
        MealPlanEntry(
          id: docs.newId(),
          day: dayKey(day),
          mealType: mealType,
          recipeId: recipe.id,
          title: recipe.title,
          servings: recipe.servings,
          updatedAt: docs.now(),
        ),
      );
    } else {
      if (!mounted) return;
      final title = await _askText('Co bude k jídlu?');
      if (title == null || title.isEmpty) return;
      await docs.saveMeal(
        MealPlanEntry(
          id: docs.newId(),
          day: dayKey(day),
          mealType: mealType,
          title: title,
          updatedAt: docs.now(),
        ),
      );
    }
  }

  Future<String?> _askText(String title, {String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Zrušit'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Uložit'),
          ),
        ],
      ),
    );
  }

  Future<void> _mealOptions(MealPlanEntry entry, Recipe? recipe) async {
    final at = servingTime(entry, ref.read(servingTimesProvider));
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (recipe != null)
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('Otevřít recept'),
                onTap: () => Navigator.of(context).pop('open'),
              ),
            if (recipe != null)
              ListTile(
                leading: const Icon(Icons.restaurant_rounded),
                title: const Text('Vařit'),
                onTap: () => Navigator.of(context).pop('cook'),
              ),
            if (recipe != null)
              ListTile(
                leading: const Icon(Icons.people_outline_rounded),
                title: Text(
                  'Počet: ${recipe.amountLabel(entry.servings ?? startServings(recipe, ref.read(defaultServingsProvider)))}',
                ),
                onTap: () => Navigator.of(context).pop('servings'),
              ),
            if (recipe != null)
              ListTile(
                key: const Key('serve-meal'),
                leading: const Icon(Icons.schedule_rounded),
                title: Text(
                  at == null
                      ? 'Kdy začít vařit?'
                      : 'Na stole v ${clockText(at)}',
                ),
                subtitle: Text(
                  at == null
                      ? 'Vyber čas podávání. Uloží se v tomto zařízení.'
                      : '${startCaption(at, recipe.effectiveTotalMinutes)} · změnit čas',
                ),
                trailing: at == null
                    ? null
                    : IconButton(
                        tooltip: 'Zrušit čas podávání',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () =>
                            Navigator.of(context).pop('forgetTime'),
                      ),
                onTap: () => Navigator.of(context).pop('serve'),
              ),
            ListTile(
              leading: const Icon(Icons.sticky_note_2_outlined),
              title: Text(
                entry.note.isEmpty
                    ? 'Přidat poznámku'
                    : 'Poznámka: ${entry.note}',
              ),
              onTap: () => Navigator.of(context).pop('note'),
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
              ),
              title: const Text('Odebrat z plánu'),
              onTap: () => Navigator.of(context).pop('remove'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'serve' && recipe != null) {
      await pickServingTime(context, ref, entry, recipe);
      return;
    }
    if (action == 'forgetTime') {
      await ref.read(servingTimesProvider.notifier).put(entry.id, null);
      return;
    }
    final docs = await ref.read(docsRepositoryProvider.future);
    switch (action) {
      case 'open':
        if (mounted) context.push(Routes.recipe(recipe!.id));
      case 'cook':
        if (mounted) {
          context.push(Routes.cook(recipe!.id, servings: entry.servings));
        }
      case 'servings':
        final text = await _askText(
          recipe!.amountInputLabel,
          initial: formatNumber(
            recipe.displayAmount(
              entry.servings ??
                  startServings(recipe, ref.read(defaultServingsProvider)),
            ),
            decimals: 3,
          ),
        );
        final value = double.tryParse((text ?? '').replaceAll(',', '.'));
        if (value != null &&
            value.isFinite &&
            value > 0 &&
            (!recipe.isMarinade || value <= 100)) {
          await docs.saveMeal(
            entry.copyWith(servings: recipe.internalAmount(value)),
          );
        }
      case 'note':
        final note = await _askText('Poznámka', initial: entry.note);
        if (note != null) await docs.saveMeal(entry.copyWith(note: note));
      case 'remove':
        await docs.deleteMeal(entry.id);
        if (mounted) {
          await ref.read(servingTimesProvider.notifier).put(entry.id, null);
        }
    }
  }

  Future<void> _shopForWeek(List<MealPlanEntry> entries) async {
    final recipes = ref.read(recipesProvider).value ?? const <Recipe>[];
    final drafts = [
      for (final entry in entries)
        if (recipes.firstWhereOrNull((r) => r.id == entry.recipeId)
            case final recipe?)
          ...recipeShoppingDrafts(
            title: recipe.title,
            recipeServings: recipe.servings,
            servings:
                entry.servings ??
                startServings(recipe, ref.read(defaultServingsProvider)),
            ingredients: [
              for (final i in recipe.ingredients)
                (name: i.name, quantity: i.quantity, unit: i.unit),
            ],
          ),
    ];
    if (drafts.isEmpty) {
      showMessage(context, 'V tomto týdnu nejsou naplánované žádné recepty.');
      return;
    }
    final listId = await pickShoppingList(
      context,
      ref,
      suggestedName: 'Týden od ${_monday.day}. ${_monday.month}.',
    );
    if (listId == null || !mounted) return;
    final docs = await ref.read(docsRepositoryProvider.future);
    final result = await docs.addToShopping(drafts, listId: listId);
    if (!mounted) return;
    showMessage(
      context,
      'Na seznam přidáno: ${result.added}, sečteno se stávajícími: ${result.merged}.',
    );
    context.push(Routes.shoppingList(listId));
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(weekPlanProvider(_monday)).value ?? const [];
    final recipes = ref.watch(recipesProvider).value ?? const <Recipe>[];
    final sunday = _monday.add(const Duration(days: 6));
    final shared = ref.watch(householdProvider).value != null;
    final times = ref.watch(servingTimesProvider);
    final aiEnabled = ref.watch(aiEnabledProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plán vaření'),
        actions: [
          if (aiEnabled)
            IconButton(
              tooltip: 'Navrhnout jídelníček s AI',
              icon: const Icon(Icons.auto_awesome_rounded),
              onPressed: () => context.push(Routes.ai),
            ),
          IconButton(
            tooltip: 'Nakoupit na tento týden',
            icon: const Icon(Icons.add_shopping_cart_rounded),
            onPressed: () => _shopForWeek(entries),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Předchozí týden',
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => _moveWeek(-1),
              ),
              Expanded(
                child: Text(
                  '${_monday.day}. ${_monday.month}. – ${sunday.day}. ${sunday.month}. ${sunday.year}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Další týden',
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () => _moveWeek(1),
              ),
            ],
          ),
          if (shared)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text(
                'Plán je společný pro celou rodinu.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
            ),
          const WishesSection(),
          for (var i = 0; i < 7; i++)
            () {
              final day = DateTime(
                _monday.year,
                _monday.month,
                _monday.day + i,
              );
              return _dayCard(
                day,
                [
                  for (final e in entries)
                    if (e.day == dayKey(day)) e,
                ],
                recipes,
                times,
              );
            }(),
        ],
      ),
    );
  }

  /// Jeden den: vlevo datum, vpravo naplánovaná jídla a pod nimi krátká
  /// tlačítka pro to, co ještě chybí. Prázdný den tak zabere jen řádek.
  Widget _dayCard(
    DateTime day,
    List<MealPlanEntry> planned,
    List<Recipe> recipes,
    Map<String, int> times,
  ) {
    final now = DateTime.now();
    final isToday = dayKey(day) == dayKey(now);
    final past = !isToday && day.isBefore(now);
    final accent = isToday
        ? AppColors.copperGold
        : past
        ? AppColors.textMuted
        : AppColors.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radius),
          border: isToday
              ? Border.all(color: AppColors.copper, width: 1.5)
              : null,
        ),
        child: HkCard(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 46,
                child: Column(
                  children: [
                    Text(
                      isToday ? 'Dnes' : _dayNames[day.weekday - 1],
                      style: TextStyle(
                        color: accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${day.day}.',
                      semanticsLabel: '${day.day}. ${day.month}.',
                      style: TextStyle(
                        fontFamily: AppText.serifFamily,
                        fontSize: 24,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final meal in MealType.all)
                      for (final entry in planned)
                        if (entry.mealType == meal)
                          _plannedMeal(
                            entry,
                            recipes.firstWhereOrNull(
                              (r) => r.id == entry.recipeId,
                            ),
                            servingTime(entry, times),
                          ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final meal in MealType.all)
                          if (!planned.any((e) => e.mealType == meal))
                            _addChip(day, meal),
                        if (planned.isNotEmpty) _moreChip(day),
                      ],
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

  /// Druhé jídlo k už naplánovanému obědu a podobně.
  Widget _moreChip(DateTime day) => ActionChip(
    tooltip: 'Přidat další jídlo ${day.day}. ${day.month}.',
    label: const Text('Další…'),
    labelStyle: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
    backgroundColor: Colors.transparent,
    side: const BorderSide(color: AppColors.outlineSoft),
    onPressed: () async {
      final meal = await showModalBottomSheet<String>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final meal in MealType.all)
                ListTile(
                  leading: const Icon(Icons.add_rounded),
                  title: Text(MealType.label(meal)),
                  onTap: () => Navigator.of(context).pop(meal),
                ),
            ],
          ),
        ),
      );
      if (meal != null && mounted) await _addMeal(day, meal);
    },
  );

  Widget _addChip(DateTime day, String meal) => ActionChip(
    tooltip: 'Přidat: ${MealType.label(meal)} ${day.day}. ${day.month}.',
    avatar: const Icon(
      Icons.add_rounded,
      size: 17,
      color: AppColors.copperGold,
    ),
    label: Text(MealType.label(meal)),
    labelStyle: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
    labelPadding: const EdgeInsets.only(right: 6),
    padding: const EdgeInsets.symmetric(horizontal: 4),
    backgroundColor: Colors.transparent,
    side: const BorderSide(color: AppColors.outlineSoft),
    onPressed: () => _addMeal(day, meal),
  );

  Widget _plannedMeal(MealPlanEntry entry, Recipe? recipe, DateTime? at) {
    final timed = at != null && recipe != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: AppColors.backgroundSecondary,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _mealOptions(entry, recipe),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                if (recipe != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.s),
                      child: SizedBox.square(
                        dimension: 54,
                        child: RecipeCover(recipe: recipe, label: false),
                      ),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        MealType.label(entry.mealType),
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        recipe?.title ?? entry.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (recipe != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            recipe.amountLabel(
                              entry.servings ??
                                  startServings(
                                    recipe,
                                    ref.read(defaultServingsProvider),
                                  ),
                            ),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      if (timed) ...[
                        const SizedBox(height: 8),
                        Text(
                          startCaption(at, recipe.effectiveTotalMinutes),
                          style: const TextStyle(
                            color: AppColors.copperGold,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Podávej v ${clockText(at)}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                      if (entry.note.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(entry.note),
                        ),
                    ],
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
