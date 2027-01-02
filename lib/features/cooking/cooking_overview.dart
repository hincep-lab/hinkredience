import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/formatters.dart';
import '../../core/kitchen_math.dart';
import '../../core/material.dart';
import '../../core/ratios.dart';
import '../../data/recipe.dart';
import 'actual_amount.dart';
import '../recipes/marinade_amount_dialog.dart';

/// Stav naposledy připravovaného vaření patří jen do tohoto zařízení.
const cookingPrepPreferenceKey = 'cooking_prep_v1';

String cookingIngredientLabel(
  Ingredient ingredient, {
  required double from,
  required double to,
}) => [
  ingredient.nameLabel(fromServings: from, toServings: to),
  ingredient.amountLabel(fromServings: from, toServings: to),
].where((part) => part.isNotEmpty).join(' · ');

/// Změněné množství nesmí zůstat odškrtnuté. Přeskládání surovin naopak
/// odškrtnutí neruší. Používáme přesnou hodnotu před zaokrouhlením.
String cookingPrepToken(
  Ingredient ingredient, {
  required double from,
  required double to,
}) => jsonEncode([
  ingredient.id,
  ingredient.nameLabel(fromServings: from, toServings: to),
  ingredient.quantity == null
      ? null
      : ingredient.quantity! * scaleFactor(from, to),
  ingredient.unit,
  ingredient.noteLabel(fromServings: from, toServings: to),
]);

class CookingPrepSheet extends StatefulWidget {
  const CookingPrepSheet({
    super.key,
    required this.recipe,
    required this.servings,
    required this.sessionId,
    required this.preferences,
    required this.onAdjust,
    this.onServingsChanged,
  });

  final Recipe recipe;
  final double servings;
  final String sessionId;
  final SharedPreferences preferences;
  final ValueChanged<Ingredient> onAdjust;
  final Future<void> Function(double)? onServingsChanged;

  @override
  State<CookingPrepSheet> createState() => _CookingPrepSheetState();
}

class _CookingPrepSheetState extends State<CookingPrepSheet> {
  late final Set<String> _ready;
  late double _servings = widget.servings;
  bool _changingServings = false;
  bool _onlyMissing = false;
  Future<void> _writes = Future<void>.value();

  String _token(Ingredient item) =>
      cookingPrepToken(item, from: widget.recipe.servings, to: widget.servings);

  @override
  void initState() {
    super.initState();
    final saved =
        widget.preferences.getStringList(cookingPrepPreferenceKey) ??
        const <String>[];
    _ready = saved.isNotEmpty && saved.first == widget.sessionId
        ? saved.skip(1).toSet()
        : <String>{};
    _ready.retainAll(widget.recipe.ingredients.map(_token).toSet());
  }

  void _toggle(String token, bool checked) {
    setState(() {
      if (checked) {
        _ready.add(token);
      } else {
        _ready.remove(token);
      }
    });
    _save();
  }

  void _save() {
    final preferences = widget.preferences;
    final snapshot = [widget.sessionId, ..._ready];
    // Po rychlém odškrtnutí více surovin musí vyhrát poslední stav.
    _writes = _writes.then((_) async {
      try {
        final saved = await preferences.setStringList(
          cookingPrepPreferenceKey,
          snapshot,
        );
        if (!saved) _showSaveFailure();
      } catch (_) {
        _showSaveFailure();
      }
    });
    unawaited(_writes);
  }

  Future<void> _changeServings() async {
    final change = widget.onServingsChanged;
    if (change == null || _changingServings) return;
    final value = widget.recipe.isMarinade
        ? await askMarinadeAmount(context, widget.recipe, _servings)
        : await showDialog<double>(
            context: context,
            builder: (context) => _ServingDialog(
              initial: _servings,
              unit: widget.recipe.yieldUnit,
            ),
          );
    if (!mounted || value == null || value == _servings) return;
    setState(() => _changingServings = true);
    try {
      await change(value);
      if (!mounted) return;
      setState(() {
        _servings = value;
        _ready.retainAll(widget.recipe.ingredients.map(_token).toSet());
      });
      _save();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Dávku se nepodařilo uložit.')),
        );
      }
    } finally {
      if (mounted) setState(() => _changingServings = false);
    }
  }

  void _showSaveFailure() {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Odškrtnutí se nepodařilo uložit.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe;
    final servings = _servings;
    final count = recipe.ingredients.where((item) {
      return _ready.contains(_token(item));
    }).length;
    final total = recipe.ingredients.length;
    final visible = _onlyMissing
        ? recipe.ingredients.where((item) => !_ready.contains(_token(item)))
        : recipe.ingredients;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
          children: [
            Text(
              'Příprava surovin',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  recipe.amountLabel(servings),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (widget.onServingsChanged != null)
                  TextButton(
                    onPressed: _changingServings ? null : _changeServings,
                    child: const Text('Změnit dávku'),
                  ),
              ],
            ),
            if (total == 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Recept nemá zapsané suroviny.'),
              )
            else ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: count / total,
                semanticsLabel: 'Připravené suroviny',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Připraveno $count z $total'),
                  FilterChip(
                    label: const Text('Jen zbývající'),
                    selected: _onlyMissing,
                    onSelected: (value) => setState(() => _onlyMissing = value),
                  ),
                ],
              ),
              if (_onlyMissing && count == total)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Všechny suroviny jsou připravené.'),
                ),
              for (final item in visible) _ingredientRow(item),
            ],
            const SizedBox(height: 12),
            RatioList(recipe: recipe),
          ],
        ),
      ),
    );
  }

  Widget _ingredientRow(Ingredient item) {
    final recipe = widget.recipe;
    final servings = _servings;
    final token = _token(item);
    final note = item.noteLabel(
      fromServings: recipe.servings,
      toServings: servings,
    );
    return Row(
      key: ValueKey('prep-${item.id}'),
      children: [
        Expanded(
          child: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _ready.contains(token),
            onChanged: (value) => _toggle(token, value ?? false),
            title: Text(
              cookingIngredientLabel(item, from: recipe.servings, to: servings),
            ),
            subtitle: note.isEmpty ? null : Text(note),
          ),
        ),
        if (item.quantity != null)
          IconButton(
            tooltip: 'Přepočítat podle ${item.name}',
            icon: const Icon(Icons.scale_outlined),
            onPressed: () => widget.onAdjust(item),
          ),
      ],
    );
  }
}

class _ServingDialog extends StatefulWidget {
  const _ServingDialog({required this.initial, required this.unit});

  final double initial;
  final String unit;

  @override
  State<_ServingDialog> createState() => _ServingDialogState();
}

class _ServingDialogState extends State<_ServingDialog> {
  late final _input = TextEditingController(
    text: formatQuantity(widget.initial),
  );

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = parseQuantity(_input.text);
    final valid = value != null && value.isFinite && value > 0;
    return AlertDialog(
      title: const Text('Změnit dávku'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _input,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Počet ${YieldUnit.noun(widget.unit)}',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          const Text(
            'Přepočítá se celé vaření. U surovin se změněným množstvím se odškrtnutí zruší.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Zrušit'),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.of(context).pop(value) : null,
          child: const Text('Přepočítat'),
        ),
      ],
    );
  }
}

/// Přehled přepočtených kroků. Výběr kroku nijak nemění aktivní časovače.
class CookingStepsSheet extends StatelessWidget {
  const CookingStepsSheet({
    super.key,
    required this.recipe,
    required this.servings,
    required this.currentIndex,
    required this.onSelect,
  });

  final Recipe recipe;
  final double servings;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = recipe.steps;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 22),
          children: [
            Text('Přehled kroků', style: theme.textTheme.titleLarge),
            Text(recipe.amountLabel(servings)),
            const SizedBox(height: 12),
            if (steps.isEmpty) const Text('Recept nemá zapsaný postup.'),
            for (var index = 0; index < steps.length; index++)
              Card(
                clipBehavior: Clip.antiAlias,
                margin: const EdgeInsets.only(bottom: 8),
                color: index == currentIndex
                    ? theme.colorScheme.secondaryContainer
                    : null,
                child: _OverviewStep(
                  key: ValueKey('overview-step-$index'),
                  step: steps[index],
                  index: index,
                  recipe: recipe,
                  servings: servings,
                  active: index == currentIndex,
                  onTap: () => onSelect(index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OverviewStep extends StatelessWidget {
  const _OverviewStep({
    super.key,
    required this.step,
    required this.index,
    required this.recipe,
    required this.servings,
    required this.active,
    required this.onTap,
  });

  final RecipeStep step;
  final int index;
  final Recipe recipe;
  final double servings;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (step.durationMinutes case final minutes? when minutes > 0)
        formatMinutes(minutes),
      if (step.temperatureC case final temperature?)
        '${formatQuantity(temperature)} °C',
      if (step.runsInParallel) 'Souběžně',
    ];
    final amounts = stepIngredients(step, recipe.ingredients).map(
      (item) =>
          cookingIngredientLabel(item, from: recipe.servings, to: servings),
    );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    active
                        ? 'Krok ${index + 1} · Teď vaříš'
                        : 'Krok ${index + 1}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
            const SizedBox(height: 4),
            Text(recipe.scaledStep(step.instruction, servings)),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                details.join(' · '),
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
            if (amounts.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                amounts.join('  /  '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
