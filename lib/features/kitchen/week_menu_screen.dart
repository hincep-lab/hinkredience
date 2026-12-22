import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/kitchen_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/material.dart';
import '../../core/sale_dishes.dart';
import '../../core/week_menu.dart';
import '../../core/widgets.dart';
import '../../data/kitchen_docs.dart';
import 'best_buy_panel.dart' show OfferPhotos, kc;
import 'sale_dish_screen.dart';
import 'sale_plan.dart';
import 'sale_recipes_screen.dart' show offerLine;

/// Týdenní jídelníček z akcí: obědy a večeře za sebou, jedno vaření na
/// několik jídel, každé vaření ze svého obchodu. Jídlo jde vyměnit, celý
/// týden uložit do plánu vaření a nakoupit po obchodech.
class WeekMenuScreen extends ConsumerStatefulWidget {
  const WeekMenuScreen({super.key, required this.candidates});

  /// Návrhy seřazené od nejlepšího (vestavěná jídla i nápady od Gemini).
  final List<DishOnSale> candidates;

  @override
  ConsumerState<WeekMenuScreen> createState() => _WeekMenuScreenState();
}

class _WeekMenuScreenState extends ConsumerState<WeekMenuScreen> {
  late DateTime _today;
  late DateTime _start;
  late String _firstMeal;
  late MenuPortions _portions;
  late WeekMenu _menu;
  bool _saving = false;

  /// Vybraný obchod (null = všechny) a jen vlastní recepty.
  String? _chain;
  bool _onlyCookbook = false;

  /// Co už je uložené – dokud se jídelníček nezmění, neukládat podruhé.
  WeekMenu? _planned;
  WeekMenu? _shopped;

  late final List<String> _chains = () {
    final counts = <String, int>{};
    for (final c in widget.candidates) {
      if (c.chain case final chain?) counts[chain] = (counts[chain] ?? 0) + 1;
    }
    return counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  }();

  List<DishOnSale> get _candidates => menuCandidates(
    widget.candidates,
    chain: _chain,
    onlyCookbook: _onlyCookbook,
  );

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    // Odpoledne už se dnes neuvaří oběd – začít večeří.
    _start = _today;
    _firstMeal = now.hour < 11 ? MealType.lunch : MealType.dinner;
    _portions = MenuPortions.read(ref.read(sharedPreferencesProvider));
    _rebuild();
  }

  void _rebuild() {
    _menu = buildWeekMenu(
      _candidates,
      _start,
      firstMeal: _firstMeal,
      portions: _portions.portions,
      mealsPerCook: _portions.meals,
    );
  }

  void _change(void Function() update) {
    setState(() {
      update();
      _rebuild();
    });
  }

  Future<void> _setPortions(MenuPortions value) async {
    _change(() => _portions = value);
    await value.save(ref.read(sharedPreferencesProvider));
  }

  void _swap(int index) {
    final next = swapCook(_menu, index, _candidates);
    if (identical(next, _menu)) {
      showMessage(context, 'Jiné jídlo z akcí teď není k dispozici.');
      return;
    }
    setState(() => _menu = next);
  }

  Future<void> _save() async {
    if (_menu.cooks.isEmpty) return;
    setState(() => _saving = true);
    try {
      for (final cook in _menu.cooks) {
        await planCook(ref, cook.item, cook.slots, _menu.portions);
      }
      if (!mounted) return;
      setState(() => _planned = _menu);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Uloženo do plánu vaření: ${_menu.cooks.length}× vaření.',
            ),
            action: SnackBarAction(
              label: 'Otevřít',
              onPressed: () => context.go(Routes.plan),
            ),
          ),
        );
    } catch (error) {
      if (mounted) showMessage(context, 'Uložení se nepovedlo: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _shop() async {
    if (_menu.cooks.isEmpty) return;
    setState(() => _saving = true);
    try {
      final lists = await shopForMenu(ref, _menu, _start);
      if (!mounted) return;
      setState(() => _shopped = _menu);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              lists == 1
                  ? 'Vytvořen nákupní seznam.'
                  : 'Vytvořeno $lists nákupních seznamů – pro každý obchod jeden.',
            ),
            action: SnackBarAction(
              label: 'Nákupy',
              onPressed: () => context.go(Routes.shopping),
            ),
          ),
        );
    } catch (error) {
      if (mounted) showMessage(context, 'Nákupní seznamy se nepovedly: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: AppColors.textSecondary, fontSize: 12.5);
    final menu = _menu;
    final needCards = menu.missingCards(
      ref.watch(bestBuyPrefsProvider.select((p) => p.cards)),
    );
    final chains = menu.chains.entries
        .map((e) => '${chainName(e.key)} ${e.value}×')
        .join(', ');
    return Scaffold(
      appBar: AppBar(title: const Text('Jídelníček z akcí')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          HkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Od kdy'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var d = 0; d < 4; d++)
                      if (DateTime(_today.year, _today.month, _today.day + d)
                          case final date)
                        ChoiceChip(
                          label: Text(
                            d == 0
                                ? 'Dnes'
                                : d == 1
                                ? 'Zítra'
                                : '${dayShort(date)} ${date.day}.',
                          ),
                          selected: _start == date,
                          onSelected: (_) => _change(() => _start = date),
                        ),
                  ],
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: MealType.lunch,
                      label: Text('Začít obědem'),
                    ),
                    ButtonSegment(
                      value: MealType.dinner,
                      label: Text('Začít večeří'),
                    ),
                  ],
                  selected: {_firstMeal},
                  onSelectionChanged: (v) =>
                      _change(() => _firstMeal = v.first),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Text('Porcí z jednoho vaření')),
                    IconButton(
                      onPressed: _portions.portions <= 2
                          ? null
                          : () => _setPortions(
                              MenuPortions(
                                _portions.portions - 1,
                                _portions.meals,
                              ),
                            ),
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                    ),
                    Text(
                      '${_portions.portions}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      onPressed: _portions.portions >= 16
                          ? null
                          : () => _setPortions(
                              MenuPortions(
                                _portions.portions + 1,
                                _portions.meals,
                              ),
                            ),
                      icon: const Icon(Icons.add_circle_outline_rounded),
                    ),
                  ],
                ),
                const Text('Na kolik jídel to vystačí'),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 1, label: Text('1')),
                      ButtonSegment(value: 2, label: Text('2')),
                      ButtonSegment(value: 3, label: Text('3')),
                      ButtonSegment(value: 4, label: Text('4')),
                    ],
                    selected: {_portions.meals},
                    onSelectionChanged: (v) =>
                        _setPortions(MenuPortions(_portions.portions, v.first)),
                  ),
                ),
                if (_chains.length > 1) ...[
                  const SizedBox(height: 12),
                  const Text('Kde nakoupit'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final chain in [null, ..._chains])
                        ChoiceChip(
                          key: ValueKey('menu-chain-${chain ?? 'all'}'),
                          label: Text(
                            chain == null ? 'Všude' : chainName(chain),
                          ),
                          selected: _chain == chain,
                          onSelected: (_) => _change(() => _chain = chain),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 4),
                SwitchListTile(
                  key: const ValueKey('menu-only-cookbook'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Jen z naší kuchařky'),
                  value: _onlyCookbook,
                  onChanged: (v) => _change(() => _onlyCookbook = v),
                ),
                const SizedBox(height: 6),
                Text(
                  'Oběd a večeře 7 dní. Jedno vaření = ${_portions.portions} '
                  'porcí na ${_portions.meals} '
                  '${_portions.meals == 1 ? 'jídlo' : 'jídla'} po sobě '
                  '(např. oběd, večeře a další den oběd).',
                  style: muted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (menu.cooks.isEmpty)
            EmptyState(
              icon: Icons.event_busy_rounded,
              title: 'Z akcí teď nejde sestavit jídelníček',
              message: _chain != null || _onlyCookbook
                  ? 'Zkuste jiný obchod nebo vypněte „Jen z naší kuchařky“.'
                  : 'Nejdřív klepněte na Najít akce. Nové letáky vycházejí '
                        'obvykle ve středu a ve čtvrtek.',
            )
          else ...[
            Text(
              'Vaří se ${menu.cooks.length}× · nákup: $chains',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              'Zlevněné zboží na celý týden: ${kc(menu.cooks.fold<double>(0, (sum, c) => sum + saleCost(c.item, servings: menu.portions.toDouble()).total))}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (needCards.isNotEmpty)
              Text(
                'Část cen platí jen s kartou nebo aplikací obchodu: '
                '${needCards.map(chainName).join(', ')}.',
                key: const ValueKey('menu-needs-card'),
                style: muted,
              ),
            if (menu.savings > 0)
              Text(
                'Na akcích ušetříte asi ${kc(menu.savings * menu.portions / Dish.servings)}',
                style: const TextStyle(
                  color: AppColors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            const SizedBox(height: 8),
            for (final (index, cook) in menu.cooks.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _CookCard(
                  cook: cook,
                  portions: menu.portions,
                  today: _today,
                  onSwap: () => _swap(index),
                ),
              ),
            if (menu.missing.isNotEmpty)
              Text(
                'Bez návrhu (málo akcí): '
                '${menu.missing.map(slotLabel).join(', ')}. Klepněte na '
                '„Vymyslet recepty“ pro další nápady.',
                style: muted,
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving || identical(_planned, menu) ? null : _save,
              icon: const Icon(Icons.event_available_rounded),
              label: Text(
                identical(_planned, menu)
                    ? 'Uloženo v plánu vaření'
                    : 'Uložit do plánu vaření',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _saving || identical(_shopped, menu) ? null : _shop,
              icon: const Icon(Icons.add_shopping_cart_rounded),
              label: Text(
                identical(_shopped, menu)
                    ? 'Nákupní seznamy vytvořeny'
                    : 'Nákupní seznamy po obchodech',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Ceny jsou jen z ověřených akčních letáků. Ostatní suroviny '
              'koupíte ve stejném obchodě za běžnou cenu.',
              style: muted,
            ),
          ],
        ],
      ),
    );
  }
}

class _CookCard extends StatelessWidget {
  const _CookCard({
    required this.cook,
    required this.portions,
    required this.today,
    required this.onSwap,
  });

  final MenuCook cook;
  final int portions;
  final DateTime today;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: AppColors.textSecondary, fontSize: 12.5);
    final item = cook.item;
    final validTo = item.validTo;
    return HkCard(
      onTap: () => item.dish.recipeId != null
          ? context.push(Routes.recipe(item.dish.recipeId!))
          : Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SaleDishScreen(item: item),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  cookLabel(cook),
                  style: const TextStyle(
                    color: AppColors.copperGold,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onSwap,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Vyměnit'),
              ),
            ],
          ),
          Text(
            item.dish.title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Text(
            [
              if (item.chain != null) 'Nákup: ${chainName(item.chain)}',
              if (validTo != null) validityLabel(validTo, today),
              if (item.dish.recipeId != null) 'z naší kuchařky',
            ].join(' · '),
            style: muted,
          ),
          if (cook.buyAhead && validTo != null)
            Text(
              'V den vaření už akce neplatí – nakupte nejpozději '
              '${dayShort(validTo)} ${validTo.day}. ${validTo.month}.',
              style: const TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          OfferPhotos([
            for (final line in saleCost(
              item,
              servings: portions.toDouble(),
            ).lines)
              line.offer,
          ]),
          for (final line in saleCost(
            item,
            servings: portions.toDouble(),
          ).lines)
            Text(
              '• ${line.packs}× ${line.offer.product}: ${offerLine(line.offer)}',
              style: muted,
            ),
          Text(
            'Zlevněné zboží na $portions porcí: '
            '${kc(saleCost(item, servings: portions.toDouble()).total)}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
