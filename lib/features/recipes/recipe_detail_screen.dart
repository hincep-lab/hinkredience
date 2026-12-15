import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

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
import 'recipe_pairings_sheet.dart';
import '../cooking/actual_amount.dart';
import '../kitchen/serving_time.dart';
import '../kitchen/wishes.dart';
import '../photos/photo_editor.dart';
import '../ai/ai_common.dart';
import '../ai/draft_review_screen.dart';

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
    servings: _servings ?? recipe.servings,
    atHomeIds: _checked,
  );

  Future<void> _toPlan(Recipe recipe) async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
      helpText: 'Kdy uvaříte „${recipe.title}“?',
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
      servings: _servings ?? recipe.servings,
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
          '„${recipe.title}“ se přesune do koše. Obnovit ho můžete v nabídce Více → Koš.',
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
    final servings = _servings ?? recipe.servings;
    final aiEnabled = ref.watch(aiEnabledProvider);
    final marinade = schnitzelMarinadeFor(
      recipe,
      ref.watch(recipesProvider).value ?? const <Recipe>[],
    );
    final shown = _mild ? withoutChilli(recipe) : recipe;
    final useAlt = _altYield && recipe.hasAltYield;
    final primaryYield = YieldUnit.normalize(recipe.yieldUnit);
    final displayYield = useAlt
        ? yieldLabel(
            roundForDisplay(servings * recipe.altYield! / recipe.servings),
            YieldUnit.normalizeVariant(recipe.altYieldUnit)!,
          )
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
              onPressed: () =>
                  context.push(Routes.cook(recipe.id, servings: _servings)),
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
                if (marinade != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const Key('recipe-marinade'),
                      onPressed: () => context.push(Routes.recipe(marinade.id)),
                      icon: const Icon(Icons.water_drop_outlined, size: 18),
                      label: const Text('Marináda na řízky'),
                    ),
                  ),
                if (!recipe.isDeleted)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const Key('recipe-pairings'),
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
                      colors: [Colors.transparent, Color(0xD9120D09)],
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
                  colors: [Colors.transparent, Color(0xAB100A06)],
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

/// Fotografie receptu v mřížce; ťuknutím na celou obrazovku.
class _GalleryTab extends StatelessWidget {
  const _GalleryTab({required this.recipe, this.onManage});

  final Recipe recipe;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final photos = recipe.photos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (photos.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.l),
            child: Text(
              'Recept zatím nemá žádnou fotografii.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              mainAxisSpacing: AppSpace.s,
              crossAxisSpacing: AppSpace.s,
            ),
            itemCount: photos.length,
            itemBuilder: (context, i) => ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.m),
              child: GestureDetector(
                onTap: () => openPhotoViewer(context, photos, initialIndex: i),
                child: RecipePhotoView(photo: photos[i]),
              ),
            ),
          ),
        if (onManage != null) ...[
          const SizedBox(height: AppSpace.m),
          OutlinedButton.icon(
            onPressed: onManage,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Spravovat fotografie'),
          ),
        ],
      ],
    );
  }
}

const _ingredientSectionNames = {
  'korpus',
  'krém',
  'poleva',
  'těsto',
  'náplň',
  'omáčka',
  'zálivka',
  'glazura',
  'posyp',
  'nálev',
  'na potření',
  'na podávání',
};

/// Některé recepty mají skupinu na začátku poznámky, např. „Krém; změklé“.
({String? heading, String detail}) _ingredientAnnotation(String note) {
  final divider = note.indexOf(';');
  final before = (divider < 0 ? note : note.substring(0, divider)).trim();
  if (!_ingredientSectionNames.contains(before.toLowerCase())) {
    return (heading: null, detail: note);
  }
  return (
    heading: before,
    detail: divider < 0 ? '' : note.substring(divider + 1).trim(),
  );
}

class _RecipeProgress extends StatelessWidget {
  const _RecipeProgress({
    required this.label,
    required this.count,
    required this.total,
  });
  final String label;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final color = count == total ? AppColors.success : AppColors.copperGold;
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: ChecklistBar(
                value: count / total,
                color: color,
                background: AppColors.outlineSoft,
                height: 5,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              '$label $count/$total',
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
        if (recipe.hasAltYield)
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
        if (scaled)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Přepočítáno z ${yieldLabel(roundForDisplay(baseShown), unit)}. '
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
            'Nevážíte předem? Klepněte na množství a zadejte, kolik suroviny '
            'máte – zbytek se přepočítá.',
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
          Text('Na vašem vybavení', style: theme.textTheme.titleMedium),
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
                          scaleAmountsInText(
                            recipe.steps[i].instruction,
                            scaleFactor(recipe.servings, servings),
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
          recipe.notes.isEmpty
              ? 'Zatím bez poznámek.'
              : scaleRangesInText(
                  recipe.notes,
                  scaleFactor(recipe.servings, servings),
                  requireUnit: true,
                ),
          style: TextStyle(
            height: 1.45,
            color: recipe.notes.isEmpty
                ? AppColors.textSecondary
                : AppColors.text,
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
                : 'AI navrhne úpravy podle vašeho vybavení a chutí. '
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
