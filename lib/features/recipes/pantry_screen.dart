import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/material.dart';
import '../../core/pantry.dart';
import '../../core/pantry_store.dart';
import '../../core/recipe_groups.dart';
import '../../data/kitchen_docs.dart' show dayKey;
import '../../data/recipe.dart' show Recipe;
import '../kitchen/add_to_shopping_sheet.dart';
import '../../core/widgets.dart';

/// „Co mám doma“: zadáte suroviny, které máte, a aplikace najde recepty,
/// které z nich uvaříte (nejdřív ty, kterým nic nechybí).
class PantryScreen extends ConsumerWidget {
  const PantryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Zásoby patří účtu. Po přepnutí účtu se načtou znovu od začátku.
    final userId = ref.watch(sessionProvider.select((s) => s.userId));
    return _PantryView(key: ValueKey(userId ?? 'local'), userId: userId);
  }
}

class _PantryView extends ConsumerStatefulWidget {
  const _PantryView({super.key, required this.userId});
  final String? userId;

  @override
  ConsumerState<_PantryView> createState() => _PantryScreenState();
}

class _PantryScreenState extends ConsumerState<_PantryView> {
  late final PantryStore _store = PantryStore(
    ref.read(sharedPreferencesProvider),
    widget.userId,
  );
  final _input = TextEditingController();
  late List<String> _items;
  bool _staples = true;
  bool _children = false;
  TimeFilter? _limit;
  final _dates = <String, String>{};

  void _forgetDate(String item) {
    _dates.remove(item);
    _store.removeDate(item);
  }

  Future<void> _expiry(String item) async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      helpText: 'Spotřebovat do · $item',
      initialDate: DateTime.tryParse(_dates[item] ?? '') ?? today,
      firstDate: DateTime(2000),
      lastDate: DateTime(2150),
    );
    if (!mounted || picked == null || !_items.contains(item)) return;
    setState(() => _dates[item] = dayKey(picked));
    await _store.setDate(item, dayKey(picked));
  }

  String _label(String item, String today) {
    final key = _dates[item];
    if (key == null) return item;
    if (key.compareTo(today) < 0) return '$item · po datu';
    if (key == today) return '$item · dnes';
    final d = DateTime.parse(key);
    return '$item · ${d.day}. ${d.month}.';
  }

  @override
  void initState() {
    super.initState();
    try {
      _items = _store.loadItems();
      for (final MapEntry(:key, :value) in _store.loadDates(_items).entries) {
        _dates[key] = dayKey(DateTime.parse(value));
      }
    } catch (_) {
      _items = [];
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _save() {
    try {
      _store.saveItems(_items);
    } catch (_) {}
  }

  void _add(String text) {
    final added = [
      for (final part in text.split(RegExp(r'[,;\n]')))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    if (added.isEmpty) return;
    setState(() {
      for (final a in added) {
        if (!_items.any((i) => i.toLowerCase() == a.toLowerCase())) {
          _items.add(a);
        }
      }
      _input.clear();
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = dayKey(now);
    final soon = dayKey(DateTime(now.year, now.month, now.day + 2));
    final valid = _items
        .where((s) => (_dates[s] ?? today).compareTo(today) >= 0)
        .toList();
    final urgent = valid.where(
      (s) => (_dates[s] ?? '9999').compareTo(soon) <= 0,
    );
    final all = ref.watch(recipesProvider).value ?? const <Recipe>[];
    final recipes = RecipeFilters(
      times: {?_limit},
      occasions: {if (_children) 'Pro děti'},
    ).apply(all);
    final matches = matchPantry(recipes, valid, withStaples: _staples);
    bool usesSoon(PantryMatch m) =>
        urgent.any((s) => m.have.any((i) => pantryHas(s, i.name)));
    final priorityRecipes = {
      for (final m in matches)
        if (usesSoon(m)) m.recipe.id,
    };
    final ordered = [
      for (final ready in [true, false])
        for (final priority in [true, false])
          for (final m in matches)
            if (m.missing.isEmpty == ready &&
                priorityRecipes.contains(m.recipe.id) == priority)
              m,
    ];
    final ready = matches.where((m) => m.missing.isEmpty).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Co mám doma'),
        actions: [
          if (_items.isNotEmpty)
            IconButton(
              tooltip: 'Vymazat vše',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () {
                setState(() {
                  for (final item in _items) {
                    _forgetDate(item);
                  }
                  _items.clear();
                });
                _save();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(
            controller: _input,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Co máte doma?',
              hintText: 'např. vejce, mouka, kuře',
              suffixIcon: IconButton(
                tooltip: 'Přidat',
                icon: const Icon(Icons.add_circle_outline_rounded),
                onPressed: () => _add(_input.text),
              ),
            ),
            onSubmitted: _add,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in _items)
                InputChip(
                  label: Text(_label(item, today)),
                  onPressed: () => _expiry(item),
                  avatar: Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                    color: valid.contains(item)
                        ? AppColors.copperGold
                        : AppColors.danger,
                  ),
                  onDeleted: () {
                    setState(() {
                      _items.remove(item);
                      _forgetDate(item);
                    });
                    _save();
                  },
                ),
            ],
          ),
          if (_items.isNotEmpty) ...[
            const Text(
              'Klepnutím na surovinu nastavíš datum spotřeby. Položky po tomto datu vynechám.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            if (_dates.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (context) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final item in _dates.keys)
                            ListTile(
                              title: Text(_label(item, today)),
                              trailing: const Icon(Icons.event_busy_rounded),
                              onTap: () {
                                Navigator.of(context).pop();
                                if (mounted) setState(() => _forgetDate(item));
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  child: const Text('Odebrat datum spotřeby'),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              children: [
                for (final limit in [
                  TimeFilter.upTo15,
                  TimeFilter.upTo40,
                  TimeFilter.upTo60,
                ])
                  ChoiceChip(
                    label: Text(limit.label),
                    selected: _limit == limit,
                    onSelected: (yes) =>
                        setState(() => _limit = yes ? limit : null),
                  ),
                FilterChip(
                  label: const Text('Pro děti'),
                  selected: _children,
                  onSelected: (yes) => setState(() => _children = yes),
                ),
              ],
            ),
          ],
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Sůl, pepř, olej a vodu mám vždy'),
            value: _staples,
            onChanged: (v) => setState(() => _staples = v),
          ),
          if (_items.isEmpty)
            const EmptyState(
              icon: Icons.kitchen_outlined,
              title: 'Napište, co máte v lednici',
              message:
                  'Najdu recepty z vaší kuchařky, které z toho uvaříte, '
                  'a ukážu, co případně chybí.',
            )
          else if (matches.isEmpty)
            const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Žádný recept se nenašel',
              message: 'Zkus změnit čas, zkontrolovat data spotřeby nebo přidat surovinu.',
            )
          else ...[
            SectionTitle(
              ready > 0
                  ? 'Uvaříte hned: $ready · další s nákupem'
                  : 'Recepty, ke kterým něco dokoupíte',
            ),
            for (final m in ordered.take(40))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HkCard(
                  onTap: () => context.push(Routes.recipe(m.recipe.id)),
                  child: Row(
                    children: [
                      Icon(
                        m.missing.isEmpty
                            ? Icons.check_circle_rounded
                            : Icons.shopping_basket_outlined,
                        color: m.missing.isEmpty
                            ? AppColors.success
                            : AppColors.copperGold,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.recipe.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              timeLabelOf(m.recipe),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (priorityRecipes.contains(m.recipe.id))
                              const Text(
                                'Spotřebuj brzy',
                                style: TextStyle(color: AppColors.copperGold),
                              ),
                            Text(
                              m.missing.isEmpty
                                  ? 'Máte všechno (${m.total} surovin)'
                                  : 'Chybí: ${m.missing.map((i) => i.name).join(', ')}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${m.have.length}/${m.total}',
                            style: const TextStyle(color: AppColors.copperGold),
                          ),
                          if (m.missing.isNotEmpty)
                            IconButton(
                              tooltip: 'Nakoupit chybějící suroviny',
                              onPressed: () => showAddRecipeToShopping(
                                context,
                                recipe: m.recipe,
                                atHomeIds: {for (final i in m.have) i.id},
                              ),
                              icon: const Icon(
                                Icons.add_shopping_cart_rounded,
                                color: AppColors.copperGold,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
