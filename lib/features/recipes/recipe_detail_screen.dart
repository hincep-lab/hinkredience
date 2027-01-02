import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/default_servings.dart';
import '../../app/kitchen_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/formatters.dart';
import '../../core/kitchen_math.dart';
import '../../core/ratios.dart';
import '../../core/material.dart';
import '../../core/personalization.dart';
import '../../core/equipment_fit.dart';
import '../../core/recipe_groups.dart'
    show PrepMethod, inferPrepMethods, isCuisineTag, savedPrepMethods;
import '../../core/screen_wake.dart';
import '../../core/recipe_time.dart';
import '../../core/recipe_pairings.dart';
import '../../core/recipe_marinades.dart';
import '../../core/recipe_link_notes.dart';
import '../../core/widgets.dart';
import '../../data/kitchen_docs.dart';
import '../../data/recipe.dart';
import '../hinkulin/hinkulin_widgets.dart';
import '../hinkulin/hinkulin_logic.dart' show clipForStep;
import '../home/home_editorial.dart' show homeEditorialSerif;
import '../home/home_widgets.dart' show RecipeArtwork;
import '../kitchen/diary_screen.dart' show diaryDate;
import '../kitchen/add_to_shopping_sheet.dart';
import 'personal_cards.dart';
import 'recipe_tag_picker.dart';
import 'marinade_picker_sheet.dart';
import 'marinade_amount_dialog.dart';
import 'recipe_pairings_sheet.dart';
import '../cooking/actual_amount.dart';
import '../kitchen/serving_time.dart';
import '../kitchen/wishes.dart';
import '../photos/photo_editor.dart';
import '../ai/ai_common.dart';
import '../ai/draft_review_screen.dart';

part 'recipe_detail/header.dart';
part 'recipe_detail/gallery_progress.dart';
part 'recipe_detail/ingredients_tab.dart';
part 'recipe_detail/steps_notes_tabs.dart';

/// Podoba receptu pro export do souboru (bez cest k souborům v telefonu).
Map<String, dynamic> recipeExportJson(Recipe recipe) {
  final json = recipe.toJson()
    ..remove('owner_id')
    ..remove('household_id');
  json['photos'] = [for (final photo in recipe.photos) photo.toRemoteJson()];
  return {'format': 'hinkredience.recipe', 'format_version': 1, 'recipe': json};
}

/// Bezpečný název souboru z názvu receptu: „Svíčková na smetaně“ → „svickova-na-smetane“.
String exportFileName(String title) {
  final slug = foldForSearch(title)
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? 'recept' : slug;
}

class RecipeDetailScreen extends ConsumerStatefulWidget {
  const RecipeDetailScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  ConsumerState<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

enum _Tab { recipe, steps, notes, gallery }

class _RecipeDetailScreenState extends ConsumerState<RecipeDetailScreen> {
  _Tab _tab = _Tab.recipe;
  final _contentStart = GlobalKey();

  void _switchTab(_Tab next) {
    // Po přečtení dlouhého postupu přepni na začátek nové záložky.
    final anchor = _contentStart.currentContext;
    if (anchor != null) {
      Scrollable.ensureVisible(
        anchor,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    }
    setState(() => _tab = next);
  }

  double? _servings;

  /// Zobrazený počet: zvolený uživatelem, jinak výchozí počet domácnosti
  /// (u receptů na porce; recept sám se nemění).
  double _shown(Recipe recipe) =>
      _servings ?? startServings(recipe, ref.read(defaultServingsProvider));

  /// Zobrazit výnos ve druhé variantě (kusy, litry…) místo hlavní.
  bool _altYield = false;
  final _checked = <String>{};

  /// Odškrtnuté (hotové) kroky postupu – příprava na režim vaření.
  final _doneSteps = <String>{};
  int _photoIndex = 0;
  int _take = 0;
  (int, String)? _cue;

  void _markIngredient(Recipe recipe, String id) {
    setState(() {
      _cue = null;
      if (_checked.remove(id)) return;
      _checked.add(id);
      final count = recipe.ingredients
          .where((item) => _checked.contains(item.id))
          .length;
      if (count == recipe.ingredients.length) {
        _cue = (++_take, 'celebrate');
      } else if (count == 1 || count == recipe.ingredients.length ~/ 2) {
        _cue = (++_take, count == 1 ? 'wink' : 'thumb_up');
      }
    });
  }

  void _markStep(Recipe recipe, String id) {
    setState(() {
      _cue = null;
      if (_doneSteps.remove(id)) return;
      _doneSteps.add(id);
      final next = recipe.steps
          .where((step) => !_doneSteps.contains(step.id))
          .firstOrNull;
      final gesture = next == null
          ? 'celebrate'
          : (clipForStep(next.instruction) ?? 'thumb_up');
      _cue = (++_take, gesture);
    });
  }

  /// Zobrazit suroviny bez chilli (jen pohled, recept se nemění).
  bool _mild = false;

  Future<void> _saveMild(Recipe recipe) async {
    final repository = await ref.read(recipeRepositoryProvider.future);
    final copy = await repository.duplicate(
      recipe.id,
      ownerId: ref.read(sessionProvider).userId,
      title: '${recipe.title} (bez chilli)',
      transform: withoutChilli,
    );
    if (!mounted || copy == null) return;
    showMessage(context, 'Uloženo jako „${copy.title}“.');
    context.push(Routes.recipe(copy.id));
  }

  Future<void> _showMarinadeUses(Recipe recipe) async {
    final catalog = ref.read(recipesProvider).value ?? const <Recipe>[];
    final id = await showMarinadePickerSheet(context, catalog, current: recipe);
    if (mounted && id != null) context.push(Routes.recipe(id));
  }

  Future<void> _showPairings(Recipe recipe) async {
    final catalog = ref.read(recipesProvider).value ?? const <Recipe>[];
    final id = await showRecipePairingsSheet(
      context,
      pairingsFor(recipe, catalog),
    );
    if (mounted && id != null) context.push(Routes.recipe(id));
  }

  Future<void> _toShopping(Recipe recipe) => showAddRecipeToShopping(
    context,
    recipe: recipe,
    servings: _shown(recipe),
    atHomeIds: _checked,
  );

  Future<void> _toPlan(Recipe recipe) async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
      helpText: 'Kdy uvaříš „${recipe.title}“?',
    );
    if (day == null || !mounted) return;
    final meal = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final type in MealType.all)
              ListTile(
                title: Text(MealType.label(type)),
                onTap: () => Navigator.of(context).pop(type),
              ),
          ],
        ),
      ),
    );
    if (meal == null) return;
    final docs = await ref.read(docsRepositoryProvider.future);
    final entry = MealPlanEntry(
      id: docs.newId(),
      day: dayKey(day),
      mealType: meal,
      recipeId: recipe.id,
      title: recipe.title,
      servings: _shown(recipe),
      updatedAt: docs.now(),
    );
    await docs.saveMeal(entry);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Naplánováno: ${MealType.label(meal)} ${day.day}. ${day.month}.',
          ),
          action: SnackBarAction(
            label: 'Zadat čas',
            onPressed: () {
              if (mounted) pickServingTime(context, ref, entry, recipe);
            },
          ),
        ),
      );
  }

  Future<void> _toggleFavorite(Recipe recipe) async {
    final repository = await ref.read(recipeRepositoryProvider.future);
    await repository.setFavorite(recipe.id, !recipe.isFavorite);
  }

  /// Přesune fotku na první místo – stane se hlavní fotkou receptu. Žádná
  /// fotka se nemaže, mění se jen pořadí (bez nové verze receptu).
  Future<void> _makeMainPhoto(Recipe recipe, int index) async {
    if (index <= 0 || index >= recipe.photos.length) return;
    final photos = [...recipe.photos];
    photos.insert(0, photos.removeAt(index));
    final repository = await ref.read(recipeRepositoryProvider.future);
    await repository.setPhotos(recipe.id, photos);
    if (!mounted) return;
    setState(() => _photoIndex = 0);
    showMessage(context, 'Hlavní fotka změněna.');
  }

  /// Nechá AI navrhnout úpravu receptu. Návrh se jen zobrazí ke kontrole;
  /// uložením vznikne nová verze a původní recept zůstane v historii.
  Future<void> _improve(Recipe recipe, {required bool withWeb}) async {
    final service = ref.read(aiServiceProvider);
    if (service == null) {
      showMessage(context, 'AI kuchař potřebuje přihlášení k účtu.');
      return;
    }
    final instruction = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _ImproveDialog(withWeb: withWeb),
    );
    if (instruction == null || !mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(
                child: Text(
                  withWeb
                      ? 'Porovnávám recept s internetem…'
                      : 'Přemýšlím nad vylepšením…',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    try {
      final proposal = await service.improve(
        recipe,
        instruction: instruction,
        withWeb: withWeb,
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      context.push(
        Routes.draft,
        extra: DraftReviewArgs(
          proposal: proposal,
          targetRecipeId: recipe.id,
          heading: withWeb ? 'Lepší postup' : 'Návrh vylepšení',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      showMessage(context, aiErrorText(error));
    }
  }

  Future<void> _share(Recipe recipe) async {
    await SharePlus.instance.share(
      ShareParams(text: recipe.toShareText(), subject: recipe.title),
    );
  }

  Future<void> _export(Recipe recipe) async {
    try {
      final json = const JsonEncoder.withIndent('  ')
          .convert(recipeExportJson(recipe));
      if (kIsWeb) {
        // Prohlížeč nemá dočasnou složku – soubor se rovnou stáhne.
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                utf8.encode(json),
                mimeType: 'application/json',
                name: '${exportFileName(recipe.title)}.json',
              ),
            ],
            fileNameOverrides: ['${exportFileName(recipe.title)}.json'],
            subject: recipe.title,
          ),
        );
        return;
      }
      final directory = await getTemporaryDirectory();
      final file = File(
        p.join(directory.path, '${exportFileName(recipe.title)}.json'),
      );
      await file.writeAsString(json);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: recipe.title,
        ),
      );
    } catch (error) {
      if (mounted) showMessage(context, 'Export se nepodařil: $error');
    }
  }

  Future<void> _duplicate(Recipe recipe) async {
    final repository = await ref.read(recipeRepositoryProvider.future);
    final copy = await repository.duplicate(
      recipe.id,
      ownerId: ref.read(sessionProvider).userId,
    );
    if (!mounted || copy == null) return;
    showMessage(context, 'Kopie vytvořena.');
    context.pushReplacement(Routes.recipe(copy.id));
  }

  Future<void> _delete(Recipe recipe) async {
    final confirmed = await confirm(
      context,
      title: 'Přesunout do koše?',
      message:
          '„${recipe.title}“ se přesune do koše. Obnovit ho můžeš v nabídce Více → Koš.',
      confirmLabel: 'Do koše',
      destructive: true,
    );
    if (!confirmed) return;
    final repository = await ref.read(recipeRepositoryProvider.future);
    await repository.softDelete(recipe.id);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    context.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Recept je v koši.'),
          action: SnackBarAction(
            label: 'Vrátit',
            onPressed: () => repository.restore(recipe.id),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(recipeProvider(widget.recipeId));
    // Při otevřeném receptu displej nezhasne (lze vypnout v nastavení).
    return KeepScreenOn(
      child: async.when(
        loading: () => Scaffold(
          appBar: AppBar(),
          body: const Center(child: CircularProgressIndicator()),
        ),
        error: (error, stack) => Scaffold(
          appBar: AppBar(),
          body: ErrorState(error: error),
        ),
        data: (recipe) => recipe == null
            ? Scaffold(
                appBar: AppBar(),
                body: const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Recept nenalezen',
                  message: 'Tento recept v kuchařce není.',
                ),
              )
            : _content(context, recipe),
      ),
    );
  }

  Widget _content(BuildContext context, Recipe recipe) {
    final theme = Theme.of(context);
    final servings = _shown(recipe);
    final aiEnabled = ref.watch(aiEnabledProvider);
    final catalog = ref.watch(recipesProvider).value ?? const <Recipe>[];
    final linkedCatalog = {
      for (final item in catalog)
        if (!item.isDeleted && item.id != recipe.id)
          item.id.toLowerCase(): item,
    };
    final linkedRecipes = [
      for (final id in recipeLinkIds(recipe.notes))
        if (linkedCatalog[id] case final item?) item,
    ];
    final marinade = schnitzelMarinadeFor(recipe, catalog);
    final shown = _mild ? withoutChilli(recipe) : recipe;
    final useAlt = !recipe.isMarinade && _altYield && recipe.hasAltYield;
    final primaryYield = YieldUnit.normalize(recipe.yieldUnit);
    final displayYield = useAlt
        ? yieldLabel(
            roundForDisplay(servings * recipe.altYield! / recipe.servings),
            YieldUnit.normalizeVariant(recipe.altYieldUnit)!,
          )
        : recipe.isMarinade
        ? recipe.amountLabel(servings)
        : yieldLabel(roundForDisplay(servings), primaryYield);
    final pans = <String>{
      for (final item in recipe.equipment)
        if (_isSizedPan(item)) item.trim(),
    };
    final scaledYield = (servings - recipe.servings).abs() > 1e-9;

    return Scaffold(
      // Hlavní akce vždy po ruce dole, i když je recept dlouhý.
      bottomNavigationBar: recipe.isDeleted
          ? null
          : _CookBar(
              onShopping: shown.ingredients.isEmpty
                  ? null
                  : () => _toShopping(shown),
              onPressed: () => context.push(
                Routes.cook(recipe.id, servings: _shown(recipe)),
              ),
            ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            titleSpacing: 0,
            title: const Text(
              'Recept',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            centerTitle: false,
            scrolledUnderElevation: 0,
            backgroundColor: AppColors.background,
            leading: const _CircleBack(),
            actions: [
              if (!recipe.isDeleted)
                HinkulinRecipeButton(
                  recipe: recipe,
                  servings: servings,
                  cue: _cue,
                ),
              _CircleAction(
                tooltip: recipe.isFavorite
                    ? 'Odebrat z oblíbených'
                    : 'Přidat mezi oblíbené',
                icon: recipe.isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_outline_rounded,
                color: recipe.isFavorite ? AppColors.favorite : null,
                onPressed: recipe.isDeleted
                    ? null
                    : () => _toggleFavorite(recipe),
              ),
              _CircleAction(
                tooltip: 'Sdílet',
                icon: Icons.ios_share_rounded,
                onPressed: () => _share(recipe),
              ),
              PopupMenuButton<String>(
                tooltip: 'Další možnosti',
                icon: const _CircleIcon(Icons.more_horiz_rounded),
                onSelected: (value) => switch (value) {
                  'edit' => context.push(Routes.editRecipe(recipe.id)),
                  'photos' => context.push(Routes.recipePhotos(recipe.id)),
                  'shopping' => _toShopping(recipe),
                  'plan' => _toPlan(recipe),
                  'wish' => addWish(context, ref, recipe: recipe),
                  'diary' => context.push(Routes.diaryFor(recipe.id)),
                  'ai_improve' => _improve(recipe, withWeb: false),
                  'ai_web' => _improve(recipe, withWeb: true),
                  'ai_chat' => context.push(Routes.aiChat(recipeId: recipe.id)),
                  'ai_similar' => context.push(
                    Routes.webSearchWith(similarRecipeId: recipe.id),
                  ),
                  'duplicate' => _duplicate(recipe),
                  'export' => _export(recipe),
                  'delete' => _delete(recipe),
                  _ => null,
                },
                itemBuilder: (context) => [
                  if (!recipe.isDeleted)
                    const PopupMenuItem(value: 'edit', child: Text('Upravit')),
                  if (!recipe.isDeleted)
                    const PopupMenuItem(
                      value: 'photos',
                      child: Text('Fotografie'),
                    ),
                  if (!recipe.isDeleted)
                    const PopupMenuItem(
                      value: 'shopping',
                      child: Text('Přidat do nákupního seznamu'),
                    ),
                  if (!recipe.isDeleted)
                    const PopupMenuItem(
                      value: 'plan',
                      child: Text('Naplánovat'),
                    ),
                  if (!recipe.isDeleted)
                    const PopupMenuItem(
                      value: 'wish',
                      child: Text('Mám na to chuť'),
                    ),
                  const PopupMenuItem(
                    value: 'diary',
                    child: Text('Historie vaření'),
                  ),
                  if (!recipe.isDeleted && aiEnabled) ...const [
                    PopupMenuItem(
                      value: 'ai_improve',
                      child: Text('Vylepšit s AI'),
                    ),
                    PopupMenuItem(
                      value: 'ai_web',
                      child: Text('Najdi lepší postup'),
                    ),
                    PopupMenuItem(
                      value: 'ai_chat',
                      child: Text('Zeptat se AI kuchaře'),
                    ),
                    PopupMenuItem(
                      value: 'ai_similar',
                      child: Text('Najít podobné na internetu'),
                    ),
                    PopupMenuDivider(),
                  ],
                  const PopupMenuItem(
                    value: 'duplicate',
                    child: Text('Duplikovat'),
                  ),
                  const PopupMenuItem(
                    value: 'export',
                    child: Text('Exportovat do souboru'),
                  ),
                  if (!recipe.isDeleted)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Přesunout do koše',
                        style: TextStyle(color: AppColors.danger),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 4),
            ],
          ),
          SliverToBoxAdapter(
            child: LayoutBuilder(
              builder: (context, constraints) => SizedBox(
                height: recipe.photos.isEmpty
                    ? (dishIllustration(recipe) == null &&
                              categoryIllustration(recipe) == null
                          ? 80
                          // Ilustrace v poměru 16 : 9, bez nadměrného ořezu.
                          : constraints.maxWidth * 9 / 16)
                    : (constraints.maxWidth * 0.62).clamp(170.0, 286.0),
                child: _PhotoHeader(
                  recipe: recipe,
                  index: _photoIndex,
                  onChanged: (index) => setState(() => _photoIndex = index),
                  onMakeMain: recipe.isDeleted
                      ? null
                      : (index) => _makeMainPhoto(recipe, index),
                  onAddPhoto: recipe.isDeleted
                      ? null
                      : () => context.push(Routes.recipePhotos(recipe.id)),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            sliver: SliverList.list(
              children: [
                Text(
                  recipe.title,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontFamily: homeEditorialSerif,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    fontSize: recipe.title.length > 32 ? 27 : 32,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 7,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _Meta(
                      icon: Icons.restaurant_rounded,
                      text: displayYield,
                      pill: true,
                      bold: true,
                    ),
                    for (final pan in pans)
                      _Meta(
                        icon: Icons.kitchen_outlined,
                        text: scaledYield ? '$pan · původní dávka' : pan,
                        pill: true,
                        bold: true,
                      ),
                    if (recipe.rating != null)
                      _Meta(
                        icon: Icons.star_rounded,
                        iconColor: AppColors.star,
                        text: formatQuantity(recipe.rating!),
                        bold: true,
                      ),
                    if (recipe.effectiveTotalMinutes > 0)
                      _Meta(
                        icon: Icons.schedule_rounded,
                        text: formatMinutes(recipe.effectiveTotalMinutes),
                      ),
                    if (recipe.category.isNotEmpty)
                      _Meta(
                        icon: Icons.local_dining_rounded,
                        text: recipe.category,
                      ),
                  ],
                ),
                if (recipe.description.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  Text(
                    recipe.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (!recipe.isDeleted && linkedRecipes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Navazující recepty', style: theme.textTheme.titleSmall),
                  for (final linked in linkedRecipes)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OutlinedButton.icon(
                        key: ValueKey('recipe-linked-${linked.id}'),
                        onPressed: () => context.push(Routes.recipe(linked.id)),
                        icon: const Icon(Icons.link_rounded, size: 18),
                        label: Text('Připravit: ${linked.title}'),
                      ),
                    ),
                ],
                if (marinade != null &&
                    !linkedRecipes.any((linked) => linked.id == marinade.id))
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const Key('recipe-marinade'),
                      onPressed: () => context.push(Routes.recipe(marinade.id)),
                      icon: const Icon(Icons.water_drop_outlined, size: 18),
                      label: const Text('Marináda na řízky'),
                    ),
                  ),
                if (!recipe.isDeleted) const SizedBox(height: 10),
                if (!recipe.isDeleted)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const Key('recipe-pairings'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onPressed: () => isMarinade(recipe)
                          ? _showMarinadeUses(recipe)
                          : _showPairings(recipe),
                      icon: const Icon(Icons.restaurant_menu_rounded, size: 18),
                      label: Text(
                        isMarinade(recipe) ? 'Hodí se k' : 'Hodí se k tomu',
                      ),
                    ),
                  ),
                if (!recipe.isDeleted) _CookedLine(recipe: recipe),
                _ConflictBanner(recipe: recipe),
                if (!recipe.isDeleted) ...[
                  DiaryReminderCard(recipeId: recipe.id),
                  ChilliCard(
                    recipe: recipe,
                    mild: _mild,
                    onMild: (value) => setState(() => _mild = value),
                    onSaveCopy: () => _saveMild(recipe),
                  ),
                ],
                if (recipe.isDeleted) ...[
                  const SizedBox(height: 12),
                  const HkCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.danger,
                        ),
                        SizedBox(width: 12),
                        Expanded(child: Text('Tento recept je v koši.')),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 6),
              ],
            ),
          ),
          PinnedHeaderSliver(
            child: ColoredBox(
              color: AppColors.background,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TabStrip(selected: _tab, onSelected: _switchTab),
                    if (_tab == _Tab.recipe && shown.ingredients.isNotEmpty)
                      _RecipeProgress(
                        label: 'Mám doma',
                        count: shown.ingredients
                            .where((i) => _checked.contains(i.id))
                            .length,
                        total: shown.ingredients.length,
                      ),
                    if (_tab == _Tab.steps && recipe.steps.isNotEmpty)
                      _RecipeProgress(
                        label: 'Hotovo',
                        count: recipe.steps
                            .where((step) => _doneSteps.contains(step.id))
                            .length,
                        total: recipe.steps.length,
                      ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(key: _contentStart, height: 6)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
            sliver: SliverList.list(
              children: [
                AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  child: KeyedSubtree(
                    key: ValueKey(_tab),
                    child: switch (_tab) {
                      _Tab.recipe => _IngredientsTab(
                        recipe: shown,
                        servings: servings,
                        useAlt: useAlt,
                        onVariant: (alt) => setState(() => _altYield = alt),
                        checked: _checked,
                        onServings: (value) =>
                            setState(() => _servings = value),
                        onToggle: (id) => _markIngredient(shown, id),
                        onShopping: () => _toShopping(shown),
                        onActual: (item) async {
                          final value = await askActualAmount(
                            context,
                            ingredient: item,
                            recipeServings: shown.servings,
                            currentServings: servings,
                          );
                          if (value != null && mounted) {
                            setState(() => _servings = value);
                          }
                        },
                      ),
                      _Tab.steps => _StepsTab(
                        recipe: recipe,
                        servings: servings,
                        done: _doneSteps,
                        onToggle: (id) => _markStep(recipe, id),
                      ),
                      _Tab.notes => _NotesTab(
                        recipe: recipe,
                        servings: servings,
                      ),
                      _Tab.gallery => _GalleryTab(
                        recipe: recipe,
                        onManage: recipe.isDeleted
                            ? null
                            : () =>
                                  context.push(Routes.recipePhotos(recipe.id)),
                      ),
                    },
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
