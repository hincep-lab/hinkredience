import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/default_servings.dart';
import '../../app/kitchen_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/formatters.dart';
import '../../core/kitchen_math.dart';
import '../../core/ratios.dart';
import '../../core/material.dart';
import '../../core/recipe_groups.dart'
    show inferPrepMethods, prepTags, sameTag, suggestedTags;
import '../../core/recipe_time.dart';
import '../../core/recipe_link_notes.dart';
import '../../core/widgets.dart';
import '../../data/recipe.dart';
import '../photos/photo_editor.dart';
import 'recipe_tag_picker.dart';
import 'recipe_link_picker.dart';
import 'recipes_screen.dart' show categoryIcon;

/// Vytvoření nového receptu nebo úprava existujícího.
class RecipeEditScreen extends ConsumerStatefulWidget {
  const RecipeEditScreen({super.key, this.recipeId, this.initialCategory});

  /// `null` = nový recept.
  final String? recipeId;
  final String? initialCategory;

  @override
  ConsumerState<RecipeEditScreen> createState() => _RecipeEditScreenState();
}

class _IngredientDraft {
  _IngredientDraft(
    this.id, {
    String quantity = '',
    String unit = '',
    String name = '',
  }) : quantity = TextEditingController(text: quantity),
       unit = TextEditingController(text: unit),
       name = TextEditingController(text: name);

  final String id;
  final TextEditingController quantity;
  final TextEditingController unit;
  final TextEditingController name;
  String note = '';

  void dispose() {
    quantity.dispose();
    unit.dispose();
    name.dispose();
  }
}

class _StepDraft {
  _StepDraft(
    this.id, {
    String instruction = '',
    String minutes = '',
    String temperature = '',
    this.kind = StepKind.auto,
    this.parallel = false,
    this.ingredientIds,
  }) : instruction = TextEditingController(text: instruction),
       minutes = TextEditingController(text: minutes),
       temperature = TextEditingController(text: temperature);

  final String id;
  final TextEditingController instruction;
  final TextEditingController minutes;
  final TextEditingController temperature;

  /// Druh kroku z hlediska času; prázdné = rozpoznat z textu.
  String kind;

  /// Krok běží současně s předchozím.
  bool parallel;

  /// Suroviny kroku (id návrhů surovin); null = nepřiřazeno, odhadne se
  /// z textu.
  Set<String>? ingredientIds;

  void dispose() {
    instruction.dispose();
    minutes.dispose();
    temperature.dispose();
  }
}

class _RecipeEditScreenState extends ConsumerState<RecipeEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  late final _servings = TextEditingController(
    text: '${ref.read(defaultServingsProvider)}',
  );
  final _prep = TextEditingController();
  final _cook = TextEditingController();
  final _rest = TextEditingController();
  final _total = TextEditingController();
  String _yieldUnit = YieldUnit.servings;

  /// Druhá varianta výnosu pro stejné suroviny („55 ks“, „1 l“…).
  final _altYield = TextEditingController();
  String? _altYieldUnit;

  /// Recept je sdílený s rodinou (vidí a upravují ho všichni členové).
  bool _shared = false;
  final _notes = TextEditingController();
  var _linkedRecipeIds = <String>[];
  final _source = TextEditingController();
  final _changeSummary = TextEditingController();

  /// Uvolnění odebraných řádků se odkládá až na zavření obrazovky.
  final _retired = <VoidCallback>[];
  final _ingredients = <_IngredientDraft>[];
  final _steps = <_StepDraft>[];
  var _photos = <RecipePhoto>[];
  var _temperatures = <String>[];
  var _equipment = <String>[];
  var _tags = <String>[];
  String _category = '';
  double? _rating;

  late String _recipeId;
  Recipe? _original;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;
  Object? _loadError;

  bool get _isNew => widget.recipeId == null;
  bool get _isMarinade => foldText(_category.trim()) == 'marinady';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repository = await ref.read(recipeRepositoryProvider.future);
      if (_isNew) {
        _recipeId = repository.newId();
        _category = widget.initialCategory ?? '';
        if (_isMarinade) {
          _servings.text = '1';
          _yieldUnit = YieldUnit.pieces;
        }
        _ingredients.add(_IngredientDraft(repository.newId()));
        _steps.add(_StepDraft(repository.newId()));
      } else {
        final recipe = await repository.getById(widget.recipeId!);
        if (recipe == null) throw StateError('Recept nenalezen.');
        _original = recipe;
        _recipeId = recipe.id;
        _title.text = recipe.title;
        _description.text = recipe.description;
        _servings.text = formatQuantity(recipe.servings);
        _prep.text = recipe.prepMinutes > 0 ? '${recipe.prepMinutes}' : '';
        _cook.text = recipe.cookMinutes > 0 ? '${recipe.cookMinutes}' : '';
        _rest.text = recipe.restMinutes > 0 ? '${recipe.restMinutes}' : '';
        _yieldUnit = YieldUnit.normalize(recipe.yieldUnit);
        _altYieldUnit = recipe.hasAltYield
            ? YieldUnit.normalizeVariant(recipe.altYieldUnit)
            : null;
        _altYield.text = recipe.hasAltYield
            ? formatQuantity(recipe.altYield!)
            : '';
        _shared = recipe.visibility == RecipeVisibility.household;
        _total.text = recipe.totalMinutes > 0 ? '${recipe.totalMinutes}' : '';
        _notes.text = recipeLinkFreeNotes(recipe.notes);
        _linkedRecipeIds = recipeLinkIds(recipe.notes);
        _source.text = recipe.sourceUrl ?? '';
        _category = recipe.category;
        if (_isMarinade && recipe.marinadeBaseKg != null) {
          _altYield.text = formatNumber(recipe.marinadeBaseKg!, decimals: 3);
          _altYieldUnit = YieldUnit.kilograms;
        }
        _rating = recipe.rating;
        _photos = [...recipe.photos];
        _temperatures = [...recipe.temperatures];
        _equipment = [...recipe.equipment];
        _tags = [...recipe.tags];
        for (final item in recipe.ingredients) {
          _ingredients.add(
            _IngredientDraft(
              item.id,
              quantity: item.quantity == null
                  ? ''
                  : formatQuantity(item.quantity!),
              unit: item.unit,
              name: item.name,
            )..note = item.note,
          );
        }
        for (final step in recipe.steps) {
          _steps.add(
            _StepDraft(
              step.id,
              instruction: step.instruction,
              minutes: step.durationMinutes == null
                  ? ''
                  : '${step.durationMinutes}',
              temperature: step.temperatureC == null
                  ? ''
                  : formatQuantity(step.temperatureC!),
              kind: step.kind,
              parallel: step.parallel,
              ingredientIds: step.ingredientRefs == null
                  ? null
                  : {
                      for (final item in resolveIngredientRefs(
                        step.ingredientRefs!,
                        recipe.ingredients,
                      ))
                        item.id,
                    },
            ),
          );
        }
      }
    } catch (error) {
      _loadError = error;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    for (final controller in [
      _title,
      _description,
      _servings,
      _altYield,
      _prep,
      _cook,
      _rest,
      _total,
      _notes,
      _source,
      _changeSummary,
    ]) {
      controller.dispose();
    }
    for (final draft in _ingredients) {
      draft.dispose();
    }
    for (final draft in _steps) {
      draft.dispose();
    }
    for (final dispose in _retired) {
      dispose();
    }
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  // ------------------------------------------------------------ fotografie

  // -------------------------------------------------------------- kategorie

  Future<void> _chooseCategory() async {
    final categories = ref.read(categoriesProvider).value ?? defaultCategories;
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (context, controller) => ListView(
          controller: controller,
          children: [
            ListTile(
              leading: const Icon(Icons.add_rounded),
              title: const Text('Nová kategorie…'),
              onTap: () => Navigator.of(sheetContext).pop('\u0000new'),
            ),
            if (_category.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.block_rounded),
                title: const Text('Bez kategorie'),
                onTap: () => Navigator.of(sheetContext).pop(''),
              ),
            const Divider(),
            for (final category in categories)
              ListTile(
                leading: Icon(categoryIcon(category)),
                title: Text(category),
                trailing: category == _category
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(category),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    if (selected == '\u0000new') {
      final name = await _askText(
        title: 'Nová kategorie',
        label: 'Název kategorie',
      );
      if (name == null || name.isEmpty) return;
      final repository = await ref.read(recipeRepositoryProvider.future);
      await repository.addCustomCategory(name);
      ref.invalidate(categoriesProvider);
      if (mounted) {
        setState(() {
          _category = name;
          _dirty = true;
        });
      }
    } else {
      setState(() {
        _category = selected;
        if (_isNew && _isMarinade) {
          _servings.text = '1';
          _yieldUnit = YieldUnit.pieces;
        }
        _dirty = true;
      });
    }
  }

  Future<String?> _askText({required String title, required String label}) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: label),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Zrušit'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Přidat'),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- uložení

  Recipe _build() {
    final now = DateTime.now().toUtc();
    final base =
        _original ??
        Recipe(
          id: _recipeId,
          title: '',
          createdAt: now,
          updatedAt: now,
          ownerId: ref.read(sessionProvider).userId,
        );
    final source = _source.text.trim();
    final ingredients = [
      for (final draft in _ingredients)
        if (draft.name.text.trim().isNotEmpty)
          Ingredient(
            id: draft.id,
            name: draft.name.text.trim(),
            quantity: parseQuantity(draft.quantity.text),
            unit: draft.unit.text.trim(),
            note: draft.note,
          ),
    ];
    return base.copyWith(
      title: _title.text.trim(),
      description: _description.text.trim(),
      category: _category,
      servings:
          parseQuantity(_servings.text) ??
          ref.read(defaultServingsProvider).toDouble(),
      householdId: _shared || _autoShare ? _householdFor(base) : null,
      visibility: (_shared || _autoShare) && _householdFor(base) != null
          ? RecipeVisibility.household
          : RecipeVisibility.private,
      yieldUnit: _yieldUnit,
      altYield: _isMarinade
          ? parseQuantity(_altYield.text)
          : (_altYieldUnit == null ? null : parseQuantity(_altYield.text)),
      altYieldUnit: _isMarinade
          ? ((parseQuantity(_altYield.text) ?? 0) > 0
                ? YieldUnit.kilograms
                : null)
          : (_altYieldUnit == null || (parseQuantity(_altYield.text) ?? 0) <= 0
                ? null
                : _altYieldUnit),
      prepMinutes: int.tryParse(_prep.text.trim()) ?? 0,
      cookMinutes: int.tryParse(_cook.text.trim()) ?? 0,
      restMinutes: int.tryParse(_rest.text.trim()) ?? 0,
      totalMinutes: int.tryParse(_total.text.trim()) ?? 0,
      temperatures: _temperatures,
      equipment: _equipment,
      tags: _tags,
      notes: withRecipeLinkNotes(_notes.text, _linkedRecipeIds),
      rating: _rating,
      photos: _photos,
      sourceUrl: source.isEmpty ? null : source,
      ingredients: ingredients,
      steps: [
        for (final draft in _steps)
          if (draft.instruction.text.trim().isNotEmpty)
            RecipeStep(
              id: draft.id,
              instruction: draft.instruction.text.trim(),
              durationMinutes: int.tryParse(draft.minutes.text.trim()),
              temperatureC: parseQuantity(draft.temperature.text),
              kind: draft.kind,
              parallel: draft.parallel,
              ingredientRefs: draft.ingredientIds == null
                  ? null
                  : ingredientRefsFor(
                      ingredients.where(
                        (i) => draft.ingredientIds!.contains(i.id),
                      ),
                      ingredients,
                    ),
            ),
      ],
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) {
      showMessage(context, 'Zkontroluj označená pole.');
      return;
    }
    setState(() => _saving = true);
    try {
      final repository = await ref.read(recipeRepositoryProvider.future);
      final recipe = _build();
      if (_isNew) {
        await repository.create(recipe);
      } else {
        await repository.update(
          recipe,
          changeSummary: _changeSummary.text.trim(),
        );
      }
      if (!mounted) return;
      _dirty = false;
      showMessage(context, _isNew ? 'Recept uložen.' : 'Změny uloženy.');
      if (_isNew) {
        context.pushReplacement(Routes.recipe(recipe.id));
      } else {
        context.pop();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, 'Uložení se nepodařilo: $error');
      }
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await confirm(
      context,
      title: 'Zahodit změny?',
      message: 'Neuložené úpravy receptu se ztratí.',
      confirmLabel: 'Zahodit',
      destructive: true,
    );
    if (discard && mounted) {
      setState(() => _dirty = false);
      // Po překreslení už PopScope odchod povolí.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.pop();
      });
    }
  }

  Future<void> _addLinkedRecipe() async {
    final catalog = ref.read(recipesProvider).value ?? const <Recipe>[];
    final id = await showRecipeLinkPicker(
      context,
      catalog,
      currentId: _recipeId,
      excludedIds: _linkedRecipeIds,
    );
    if (!mounted || id == null) return;
    final normalized = id.toLowerCase();
    if (normalized == _recipeId.toLowerCase() ||
        _linkedRecipeIds.contains(normalized)) {
      return;
    }
    setState(() {
      _linkedRecipeIds.add(normalized);
      _dirty = true;
    });
  }

  // ------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final title = _isNew ? 'Nový recept' : 'Upravit recept';
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ErrorState(error: _loadError!),
      );
    }

    final theme = Theme.of(context);
    final pieces = _yieldUnit == YieldUnit.pieces;
    final linkedCatalog = {
      for (final recipe in ref.watch(recipesProvider).value ?? const <Recipe>[])
        if (!recipe.isDeleted) recipe.id.toLowerCase(): recipe,
    };

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            TextButton(
              onPressed: _saving ? null : _save,
              child: const Text('Uložit'),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Form(
          key: _formKey,
          onChanged: _markDirty,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              _photoStrip(),
              const SizedBox(height: 16),
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Název receptu *'),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Recept potřebuje název.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Krátký popis'),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _chooseCategory,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Kategorie',
                    suffixIcon: Icon(Icons.expand_more_rounded),
                  ),
                  isEmpty: _category.isEmpty,
                  child: _category.isEmpty ? null : Text(_category),
                ),
              ),
              const SizedBox(height: 12),
              if (_isMarinade) ...[
                TextFormField(
                  key: const ValueKey('marinade-base-kg'),
                  controller: _altYield,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Výchozí hmotnost masa (kg)',
                    hintText: 'např. 1,6',
                    helperText: 'Nepovinné, pokud jde o směs do skleničky.',
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) return null;
                    final parsed = parseQuantity(value!);
                    return parsed == null || parsed <= 0 || parsed > 100
                        ? 'Zadej hmotnost 0–100 kg.'
                        : null;
                  },
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    'Zapsané suroviny odpovídají jedné dávce na tuto váhu masa. '
                    'Při přípravě zadáš skutečnou hmotnost.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ] else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _servings,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: pieces ? 'Počet kusů' : 'Počet porcí',
                        ),
                        validator: (value) {
                          final parsed = parseQuantity(value ?? '');
                          return parsed == null || parsed <= 0
                              ? 'Zadej číslo.'
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: YieldUnit.servings,
                            label: Text('Porce'),
                          ),
                          ButtonSegment(
                            value: YieldUnit.pieces,
                            label: Text('Kusy'),
                          ),
                        ],
                        selected: {_yieldUnit},
                        onSelectionChanged: (selection) => setState(() {
                          _yieldUnit = selection.first;
                          if (_altYieldUnit == _yieldUnit) _altYieldUnit = null;
                          _dirty = true;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _altYield,
                        enabled: _altYieldUnit != null,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Nebo také (nepovinné)',
                          hintText: 'např. 55',
                        ),
                        validator: (value) {
                          if (_altYieldUnit == null) return null;
                          final parsed = parseQuantity(value ?? '');
                          return parsed == null || parsed <= 0
                              ? 'Zadej číslo.'
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: DropdownButton<String?>(
                        value: _altYieldUnit,
                        hint: const Text('jednotka'),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('bez varianty'),
                          ),
                          for (final unit in YieldUnit.variants)
                            if (unit != _yieldUnit)
                              DropdownMenuItem(value: unit, child: Text(unit)),
                        ],
                        onChanged: (value) => setState(() {
                          _altYieldUnit = value;
                          _dirty = true;
                        }),
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    'Stejné množství surovin jinak: třeba 10 porcí = 55 ks, '
                    'nebo 4 porce = 1 l omáčky. V receptu si pak přepneš.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _minutesField(_prep, 'Aktivně (min)')),
                  const SizedBox(width: 10),
                  Expanded(child: _minutesField(_cook, 'Vaření (min)')),
                  const SizedBox(width: 10),
                  Expanded(child: _minutesField(_rest, 'Čekání (min)')),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  'Aktivně = práce u linky. Vaření = pečení, dušení, smažení. '
                  'Čekání = kynutí, marinování, chlazení, odpočinek.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Nápověda se přepočítává průběžně při psaní časů i kroků.
              ListenableBuilder(
                listenable: Listenable.merge([
                  _prep,
                  _cook,
                  _rest,
                  for (final step in _steps) ...[
                    step.instruction,
                    step.minutes,
                  ],
                ]),
                builder: (context, _) {
                  final auto = _build().copyWith(totalMinutes: 0).timeBreakdown;
                  return _minutesField(
                    _total,
                    'Celkový čas ručně (min)',
                    helper: auto.total > 0
                        ? 'Nevyplněno = spočítá se ${formatMinutes(auto.total)}'
                              '${auto.passive > 0 ? ' (z toho čekání ${formatMinutes(auto.passive)})' : ''}'
                              ' z časů výše a z kroků postupu.'
                        : 'Nevyplněno = spočítá se z časů výše a z kroků postupu.',
                  );
                },
              ),

              if ((ref.watch(shareAllRecipesProvider).value ?? false) ||
                  ref.watch(householdProvider).value != null ||
                  _shared) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.group_outlined),
                  title: const Text('Sdílet s rodinou'),
                  subtitle: Text(
                    _autoShare
                        ? 'Sdílí se automaticky (Více → Rodina).'
                        : 'Recept uvidí a budou moct upravit všichni '
                              'členové rodiny.',
                  ),
                  value: _shared || _autoShare,
                  onChanged: _autoShare
                      ? null
                      : (value) => setState(() {
                          _shared = value;
                          _dirty = true;
                        }),
                ),
                const SizedBox(height: 8),
              ],
              const SectionTitle('Suroviny'),
              for (var i = 0; i < _ingredients.length; i++) _ingredientRow(i),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    final repository = await ref.read(
                      recipeRepositoryProvider.future,
                    );
                    setState(
                      () => _ingredients.add(
                        _IngredientDraft(repository.newId()),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Přidat surovinu'),
                ),
              ),

              const SectionTitle('Postup'),
              for (var i = 0; i < _steps.length; i++) _stepCard(i),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    final repository = await ref.read(
                      recipeRepositoryProvider.future,
                    );
                    setState(() => _steps.add(_StepDraft(repository.newId())));
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Přidat krok'),
                ),
              ),

              const SectionTitle('Teploty'),
              _TagEditor(
                values: _temperatures,
                hint: 'např. Trouba 150 °C, sonda 68 °C',
                onChanged: (values) => setState(() {
                  _temperatures = values;
                  _dirty = true;
                }),
              ),

              const SectionTitle('Kuchyňské vybavení'),
              _TagEditor(
                values: _equipment,
                hint: 'např. Trouba, litinový hrnec',
                onChanged: (values) => setState(() {
                  _equipment = values;
                  _dirty = true;
                }),
              ),

              const SectionTitle('Štítky'),
              RecipeTagPicker(
                tags: _tags,
                suggest: () => inferPrepMethods(_build()),
                onChanged: (next) => setState(() {
                  _tags = next;
                  _dirty = true;
                }),
              ),
              const SizedBox(height: 8),
              _TagEditor(
                values: [
                  for (final t in _tags)
                    if (!_isKnownTag(t)) t,
                ],
                hint: 'vlastní štítek, např. Vánoce, Grilovačka',
                onChanged: (values) => setState(() {
                  _tags = [
                    for (final t in _tags)
                      if (_isKnownTag(t)) t,
                    ...values,
                  ];
                  _dirty = true;
                }),
              ),

              const SectionTitle('Navazující recepty'),
              const Text(
                'Připoj marinádu, omáčku, těsto, přílohu nebo jakýkoli další recept.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              for (final id in _linkedRecipeIds)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.link_rounded),
                  title: Text(linkedCatalog[id]?.title ?? 'Nedostupný recept'),
                  subtitle: linkedCatalog[id] == null
                      ? null
                      : Text(linkedCatalog[id]!.category),
                  trailing: IconButton(
                    key: ValueKey('recipe-link-remove-$id'),
                    tooltip: 'Odebrat odkaz',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _linkedRecipeIds.remove(id);
                      _dirty = true;
                    }),
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const Key('recipe-link-add'),
                  onPressed: _addLinkedRecipe,
                  icon: const Icon(Icons.add_link_rounded),
                  label: const Text('Přidat odkaz na recept'),
                ),
              ),
              const SectionTitle('Hodnocení'),
              Align(
                alignment: Alignment.centerLeft,
                child: StarRating(
                  value: _rating,
                  size: 32,
                  onChanged: (value) => setState(() {
                    _rating = value;
                    _dirty = true;
                  }),
                ),
              ),

              const SectionTitle('Poznámky'),
              TextFormField(
                controller: _notes,
                textCapitalization: TextCapitalization.sentences,
                minLines: 3,
                maxLines: 10,
                decoration: const InputDecoration(
                  hintText: 'Tipy, zkušenosti, co příště udělat jinak…',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _source,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Zdroj (odkaz)',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
              ),
              if (!_isNew) ...[
                const SectionTitle('Historie úprav'),
                TextFormField(
                  controller: _changeSummary,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Co a proč se změnilo?',
                    helperText:
                        'Uloží se jako verze ${(_original?.currentVersion ?? 1) + 1}. '
                        'Předchozí verze zůstane zachována.',
                    helperMaxLines: 3,
                  ),
                ),
              ],
              const SizedBox(height: 28),
              CopperButton(
                label: _isNew ? 'Uložit recept' : 'Uložit změny',
                icon: Icons.check_rounded,
                busy: _saving,
                onPressed: _save,
              ),
              if (_isNew) ...[
                const SizedBox(height: 10),
                Text(
                  '* povinné pole',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _minutesField(
    TextEditingController controller,
    String label, {
    String? helper,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 3,
      ),
    );
  }

  /// Všechny recepty se sdílejí automaticky (nastavení v Rodině).
  bool get _autoShare =>
      ref.read(shareAllRecipesProvider).value == true &&
      ref.read(householdProvider).value != null;

  /// Rodina, se kterou se recept sdílí (stávající, jinak rodina uživatele).
  String? _householdFor(Recipe base) =>
      base.householdId ?? ref.read(householdProvider).value?.id;

  Widget _photoStrip() => PhotoListEditor(
    recipeId: _recipeId,
    photos: _photos,
    onChanged: (photos) => setState(() {
      _photos = photos;
      _dirty = true;
    }),
  );

  Widget _ingredientRow(int index) {
    final draft = _ingredients[index];
    return Padding(
      key: ValueKey(draft.id),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 68,
            child: TextFormField(
              controller: draft.quantity,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                hintText: 'Množ.',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 14,
                ),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                return text.isNotEmpty && parseQuantity(text) == null
                    ? 'Číslo'
                    : null;
              },
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 64,
            child: TextFormField(
              controller: draft.unit,
              textAlign: TextAlign.center,
              autocorrect: false,
              decoration: const InputDecoration(
                hintText: 'Jedn.',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextFormField(
              controller: draft.name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Surovina'),
            ),
          ),
          IconButton(
            tooltip: 'Odebrat surovinu',
            icon: const Icon(
              Icons.close_rounded,
              color: AppColors.textSecondary,
            ),
            onPressed: () => setState(() {
              _retired.add(_ingredients.removeAt(index).dispose);
              _dirty = true;
            }),
          ),
        ],
      ),
    );
  }

  Widget _stepCard(int index) {
    final draft = _steps[index];
    return Padding(
      key: ValueKey(draft.id),
      padding: const EdgeInsets.only(bottom: 10),
      child: HkCard(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 12),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  'Krok ${index + 1}',
                  style: const TextStyle(
                    color: AppColors.copperGold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Posunout nahoru',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                  onPressed: index == 0
                      ? null
                      : () => setState(() {
                          _steps.insert(index - 1, _steps.removeAt(index));
                          _dirty = true;
                        }),
                ),
                IconButton(
                  tooltip: 'Posunout dolů',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_downward_rounded, size: 20),
                  onPressed: index == _steps.length - 1
                      ? null
                      : () => setState(() {
                          _steps.insert(index + 1, _steps.removeAt(index));
                          _dirty = true;
                        }),
                ),
                IconButton(
                  tooltip: 'Odebrat krok',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () => setState(() {
                    _retired.add(_steps.removeAt(index).dispose);
                    _dirty = true;
                  }),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                children: [
                  TextFormField(
                    controller: draft.instruction,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 2,
                    maxLines: 8,
                    decoration: const InputDecoration(hintText: 'Co udělat…'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: draft.minutes,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Čas (min)',
                            prefixIcon: Icon(Icons.timer_outlined, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: draft.temperature,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Teplota (°C)',
                            prefixIcon: Icon(
                              Icons.thermostat_rounded,
                              size: 20,
                            ),
                          ),
                          validator: (value) {
                            final text = value?.trim() ?? '';
                            return text.isNotEmpty &&
                                    parseQuantity(text) == null
                                ? 'Zadej číslo.'
                                : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Druh času',
                            contentPadding: EdgeInsets.fromLTRB(12, 4, 8, 4),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: draft.kind,
                              isDense: true,
                              isExpanded: true,
                              items: [
                                DropdownMenuItem(
                                  value: StepKind.auto,
                                  child: Text(
                                    'Automaticky (${_kindName(inferKind(draft.instruction.text))})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const DropdownMenuItem(
                                  value: StepKind.active,
                                  child: Text('Aktivní příprava'),
                                ),
                                const DropdownMenuItem(
                                  value: StepKind.cook,
                                  child: Text('Vaření / pečení'),
                                ),
                                const DropdownMenuItem(
                                  value: StepKind.passive,
                                  child: Text('Čekání'),
                                ),
                              ],
                              onChanged: (value) => setState(() {
                                draft.kind = value ?? StepKind.auto;
                                _dirty = true;
                              }),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (index > 0)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text('Probíhá současně s předchozím krokem'),
                      subtitle: draft.parallel
                          ? const Text('Celkový čas neprodlužuje.')
                          : inferParallel(draft.instruction.text)
                          ? const Text(
                              'Rozpoznáno z textu („mezitím“, „zatímco“…).',
                            )
                          : null,
                      value:
                          draft.parallel ||
                          inferParallel(draft.instruction.text),
                      onChanged: inferParallel(draft.instruction.text)
                          ? null
                          : (value) => setState(() {
                              draft.parallel = value ?? false;
                              _dirty = true;
                            }),
                    ),
                  _stepIngredientPicker(draft),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Které suroviny se v kroku použijí (zobrazí se u kroku v Postupu).
  Widget _stepIngredientPicker(_StepDraft draft) {
    final named = [
      for (final item in _ingredients)
        if (item.name.text.trim().isNotEmpty) item,
    ];
    if (named.isEmpty) return const SizedBox.shrink();
    final selected =
        draft.ingredientIds ??
        {
          for (final item in ingredientsInStep(
            RecipeStep(id: draft.id, instruction: draft.instruction.text),
            [
              for (final d in named)
                Ingredient(id: d.id, name: d.name.text.trim()),
            ],
          ))
            item.id,
        };
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            draft.ingredientIds == null
                ? 'Suroviny v kroku (odhad z textu – klepnutím upravíš)'
                : 'Suroviny v kroku',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in named)
                FilterChip(
                  label: Text(
                    item.note.trim().isEmpty
                        ? item.name.text.trim()
                        : '${item.name.text.trim()} · ${item.note.trim()}',
                  ),
                  selected: selected.contains(item.id),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (on) => setState(() {
                    final next = {...selected};
                    on ? next.add(item.id) : next.remove(item.id);
                    draft.ingredientIds = next;
                    _dirty = true;
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _kindName(String kind) => switch (kind) {
    StepKind.cook => 'vaření',
    StepKind.passive => 'čekání',
    _ => 'aktivní',
  };
}

/// Editor krátkých štítků (teploty, vybavení).
class _TagEditor extends StatefulWidget {
  const _TagEditor({
    required this.values,
    required this.hint,
    required this.onChanged,
  });

  final List<String> values;
  final String hint;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_TagEditor> createState() => _TagEditorState();
}

class _TagEditorState extends State<_TagEditor> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    _controller.clear();
    if (widget.values.contains(value)) return;
    widget.onChanged([...widget.values, value]);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.values.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in widget.values)
                  InputChip(
                    label: Text(value),
                    onDeleted: () => widget.onChanged([
                      for (final v in widget.values)
                        if (v != value) v,
                    ]),
                    deleteButtonTooltipMessage: 'Odebrat',
                  ),
              ],
            ),
          ),
        TextField(
          controller: _controller,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _add(),
          decoration: InputDecoration(
            hintText: widget.hint,
            suffixIcon: IconButton(
              tooltip: 'Přidat',
              icon: const Icon(Icons.add_rounded),
              onPressed: _add,
            ),
          ),
        ),
      ],
    );
  }
}

/// Štítek z nabídky (způsob přípravy nebo příležitost), ne vlastní.
bool _isKnownTag(String tag) =>
    [...prepTags, ...suggestedTags].any((t) => sameTag(t, tag));
