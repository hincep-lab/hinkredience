import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/kitchen_providers.dart';
import '../../app/providers.dart';
import '../../core/app_colors.dart';
import '../../core/kitchen_math.dart';
import '../../core/material.dart';
import '../../core/shopping.dart';
import '../../core/shopping_photo.dart';
import '../../core/widgets.dart';
import '../../data/kitchen_docs.dart';
import '../../core/best_buy.dart';
import '../hinkulin/hinkulin_widgets.dart' show HinkulinReaction;
import 'best_buy_panel.dart';
import 'shopping_lists_screen.dart';

/// Množství položky k zobrazení („1,5 kg“, „3 ks“).
String shoppingAmount(ShoppingItem item) =>
    formatTotalAmount(item.quantity, item.unit);

/// Jeden nákupní seznam: položky po kategoriích, velká zaškrtávátka,
/// koupené zešednou (jdou vrátit), přidávání tlačítkem dole.
class ShoppingScreen extends ConsumerStatefulWidget {
  const ShoppingScreen({super.key, required this.listId});

  final String listId;

  @override
  ConsumerState<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends ConsumerState<ShoppingScreen> {
  String get listId => widget.listId;
  bool _onlyMissing = false;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    while (true) {
      if (!context.mounted) return;
      final result = await showShoppingItemSheet(context);
      if (result == null) return;
      final docs = await ref.read(docsRepositoryProvider.future);
      await docs.addToShopping([result.draft], listId: listId);
      if (!result.again) return;
    }
  }

  Future<void> _toggle(WidgetRef ref, ShoppingItem item) async {
    final docs = await ref.read(docsRepositoryProvider.future);
    await docs.saveShoppingItem(item.copyWith(checked: !item.checked));
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    ShoppingItem item,
  ) async {
    final result = await showShoppingItemSheet(context, item: item);
    if (result == null) return;
    final d = result.draft;
    final docs = await ref.read(docsRepositoryProvider.future);
    final current = (await docs.shopping(listId: listId))
        .where((i) => i.id == item.id)
        .firstOrNull;
    if (current == null) return;
    await docs.saveShoppingItem(
      current.copyWith(
        name: d.name,
        quantity: d.quantity,
        unit: d.unit,
        category: d.category,
        note: d.note,
        photoBase64: d.photoBase64,
      ),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    ShoppingItem item,
  ) async {
    final docs = await ref.read(docsRepositoryProvider.future);
    await docs.deleteShoppingItems([item.id]);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('„${item.name}“ odstraněno'),
          action: SnackBarAction(
            label: 'Vrátit',
            onPressed: () => docs.saveShoppingItem(item),
          ),
        ),
      );
  }

  Future<void> _clearChecked(BuildContext context, WidgetRef ref) async {
    final docs = await ref.read(docsRepositoryProvider.future);
    final count = await docs.clearChecked(listId);
    if (context.mounted && count > 0) {
      showMessage(context, 'Odstraněno nakoupených položek: $count');
    }
  }

  Future<void> _share(ShoppingList list, List<ShoppingItem> items) async {
    final open = [
      for (final i in items)
        if (!i.checked) i,
    ];
    if (open.isEmpty) return;
    final text = [
      list.name,
      for (final category in ShoppingCategory.all)
        if (open.where((i) => categoryOf(i) == category).toList()
            case final group when group.isNotEmpty) ...[
          '',
          '${ShoppingCategory.label(category)}:',
          for (final item in group) '• ${itemLine(item)}',
        ],
    ].join('\n');
    await SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  Widget build(BuildContext context) {
    final listAsync = ref.watch(shoppingListProvider(listId));
    final itemsAsync = ref.watch(shoppingItemsProvider(listId));
    final list = listAsync.value;
    final items = itemsAsync.value ?? const <ShoppingItem>[];

    if (list == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Nákupní seznam')),
        body: listAsync.isLoading
            ? const Center(child: CircularProgressIndicator())
            : const EmptyState(
                icon: Icons.remove_shopping_cart_outlined,
                title: 'Seznam neexistuje',
                message: 'Byl smazán, nebo ještě nedorazil z jiného zařízení.',
              ),
      );
    }

    final remaining = items.where((i) => !i.checked).length;
    final checked = items.length - remaining;
    final hideDone = _onlyMissing && remaining > 0 && checked > 0;
    final prefs = ref.watch(bestBuyPrefsProvider);
    final offers = ref.watch(priceOffersProvider).value ?? const <PriceOffer>[];
    final best = prefs.enabled ? ref.watch(bestBuyProvider(listId)) : null;
    final today = DateTime.now();
    final byStore =
        prefs.enabled &&
        prefs.multiStore &&
        prefs.groupByStore &&
        best != null &&
        best.combination.isNotEmpty;

    Widget tile(ShoppingItem item) {
      // Štítek odpovídá zvolenému režimu: „Jeden obchod“ jen vybraný
      // obchod, „Více obchodů“ kombinace. Dokud plán není, nejlevnější akce.
      final tag = !prefs.enabled || item.checked
          ? null
          : best != null
          ? best.tagOffer(item.id, multiStore: prefs.multiStore)
          : bestOfferFor(
              buyItemOf(item),
              offers,
              today,
              loyaltyChains: prefs.cards,
            )?.offer;
      return _ItemTile(
        key: ValueKey(item.id),
        item: item,
        onToggle: () => _toggle(ref, item),
        onEdit: () => _edit(context, ref, item),
        onRemove: () => _remove(context, ref, item),
        tag: tag == null
            ? null
            : OfferTag(
                offer: tag,
                onTap: () => showOfferDetail(
                  context,
                  tag,
                  unverified: unverifiedOffersFor(
                    buyItemOf(item),
                    offers,
                    today,
                  ),
                ),
              ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(list.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: prefs.enabled
                ? 'Skrýt nejvýhodnější nákup'
                : 'Zobrazit nejvýhodnější nákup',
            icon: Icon(
              prefs.enabled ? Icons.savings_rounded : Icons.savings_outlined,
              color: prefs.enabled ? AppColors.copperGold : null,
            ),
            onPressed: () => ref
                .read(bestBuyPrefsProvider.notifier)
                .update(prefs.copyWith(enabled: !prefs.enabled)),
          ),
          IconButton(
            tooltip: 'Sdílet seznam jako text',
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: remaining == 0 ? null : () => _share(list, items),
          ),
          ShoppingListMenu(
            list: list,
            onDeleted: () {
              if (context.mounted && context.canPop()) context.pop();
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(58),
            ),
            onPressed: () => _add(context, ref),
            icon: const Icon(Icons.add_rounded, size: 26),
            label: const Text('Přidat položku', style: TextStyle(fontSize: 18)),
          ),
        ),
      ),
      body: Column(
        children: [
          _Progress(
            remaining: remaining,
            total: items.length,
            shared: list.shared,
            hideDone: hideDone,
            onToggle: () => setState(() => _onlyMissing = !_onlyMissing),
          ),
          if (items.isNotEmpty) BestBuyPanel(listId: listId),
          Expanded(
            child: items.isEmpty
                ? const EmptyState(
                    icon: Icons.shopping_basket_outlined,
                    title: 'Seznam je prázdný',
                    message:
                        'Přidej položku tlačítkem dole, nebo v receptu '
                        'zvol ⋯ → Přidat do nákupního seznamu. Stejné '
                        'suroviny se samy sečtou.',
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                    children: [
                      if (byStore) ...[
                        // Varianta „více obchodů“: položky podle prodejen.
                        for (final entry
                            in best.combinationByStore.entries) ...[
                          _StoreHeader(
                            title: entry.key.label,
                            subtotal: entry.value.fold<double>(
                              0.0,
                              (sum, p) => sum + p.cost,
                            ),
                          ),
                          for (final p in entry.value)
                            if (items
                                    .where((i) => i.id == p.item.id)
                                    .firstOrNull
                                case final item?)
                              tile(item),
                        ],
                        if (best.combinationMissing.isNotEmpty) ...[
                          const _StoreHeader(title: 'Bez známé ceny'),
                          for (final m in best.combinationMissing)
                            if (items.where((i) => i.id == m.id).firstOrNull
                                case final item?)
                              tile(item),
                        ],
                        if (checked > 0 && !hideDone) ...[
                          const _StoreHeader(title: 'Nakoupeno'),
                          for (final item in items)
                            if (item.checked) tile(item),
                        ],
                      ] else
                        for (final category in ShoppingCategory.all)
                          if (items
                                  .where(
                                    (i) =>
                                        (!hideDone || !i.checked) &&
                                        categoryOf(i) == category,
                                  )
                                  .toList()
                              case final group when group.isNotEmpty) ...[
                            _CategoryHeader(
                              category: category,
                              remaining: group.where((i) => !i.checked).length,
                            ),
                            for (final item in [
                              ...group.where((i) => !i.checked),
                              ...group.where((i) => i.checked),
                            ])
                              tile(item),
                          ],
                      if (checked > 0 && !hideDone)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 20, 8, 0),
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                            ),
                            onPressed: () => _clearChecked(context, ref),
                            icon: const Icon(Icons.delete_sweep_outlined),
                            label: Text('Odstranit nakoupené ($checked)'),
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

/// „Kuřecí stehna s kostí – 1,5 kg (poznámka)“.
String itemLine(ShoppingItem item) {
  final amount = shoppingAmount(item);
  return [
    item.name,
    if (amount.isNotEmpty) ' – $amount',
    if (item.note.isNotEmpty) ' (${item.note})',
  ].join();
}

class _Progress extends StatelessWidget {
  const _Progress({
    required this.remaining,
    required this.total,
    required this.shared,
    required this.hideDone,
    required this.onToggle,
  });

  final int remaining;
  final int total;
  final bool shared;
  final bool hideDone;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    if (total == 0 && !shared) return const SizedBox.shrink();
    final complete = remaining == 0 && total > 0;
    final accent = complete ? AppColors.success : AppColors.copperGold;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: HkCard(
        padding: const EdgeInsets.fromLTRB(14, 8, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (shared)
                        const Text(
                          'Rodinný seznam',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      Text(
                        remainingLabel(remaining, total),
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                if (remaining > 0 && remaining < total)
                  TextButton(
                    onPressed: onToggle,
                    child: Text(
                      hideDone ? 'Ukázat vše' : 'Jen chybějící',
                      style: const TextStyle(fontSize: 13),
                    ),
                  )
                else if (complete)
                  const SizedBox.square(
                    dimension: 44,
                    child: HinkulinReaction(
                      cue: (1, 'celebrate'),
                      size: 44,
                      fallback: Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.success,
                      ),
                    ),
                  ),
              ],
            ),
            if (total > 0) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: ChecklistBar(
                  value: (total - remaining) / total,
                  height: 8,
                  background: AppColors.outline,
                  color: accent,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({required this.category, required this.remaining});

  final String category;
  final int remaining;

  static IconData icon(String category) => switch (category) {
    ShoppingCategory.meat => Icons.set_meal_outlined,
    ShoppingCategory.vegetables => Icons.eco_outlined,
    ShoppingCategory.dairy => Icons.egg_outlined,
    ShoppingCategory.spices => Icons.grass_outlined,
    _ => Icons.shopping_basket_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 10, 8, 5),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.copper.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon(category), size: 18, color: AppColors.copperGold),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ShoppingCategory.label(category),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFamily: 'NotoSerifHome',
              ),
            ),
          ),
          if (remaining > 0)
            Text(
              '$remaining',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

/// Nadpis skupiny podle prodejny (varianta více obchodů).
class _StoreHeader extends StatelessWidget {
  const _StoreHeader({required this.title, this.subtotal});

  final String title;
  final double? subtotal;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 10, 8, 5),
      child: Row(
        children: [
          const Icon(
            Icons.store_outlined,
            size: 20,
            color: AppColors.copperGold,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFamily: AppText.serifFamily,
              ),
            ),
          ),
          if (subtotal != null)
            Text(
              kc(subtotal!),
              style: const TextStyle(color: AppColors.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onEdit,
    required this.onRemove,
    this.tag,
  });

  final ShoppingItem item;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  /// Štítek ověřené akce (obchod, cena, platnost).
  final Widget? tag;

  @override
  Widget build(BuildContext context) {
    final amount = shoppingAmount(item);
    final done = item.checked;
    final subtitle = [
      if (item.note.isNotEmpty) item.note,
      if (item.sources.isNotEmpty) item.sources.join(', '),
    ].join(' · ');
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete_outline_rounded),
      ),
      onDismissed: (_) => onRemove(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Material(
          color: done ? AppColors.backgroundSecondary : AppColors.card,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onEdit,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                      child: Row(
                        children: [
                          if (decodeShoppingPhoto(item.photoBase64)
                              case final bytes?) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                bytes,
                                key: ValueKey('shopping-photo-${item.id}'),
                                width: 52,
                                height: 52,
                                fit: BoxFit.cover,
                                cacheWidth: 160,
                                errorBuilder: (_, _, _) => const SizedBox(
                                  width: 52,
                                  height: 52,
                                  child: Icon(Icons.broken_image_outlined),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: done
                                        ? FontWeight.w400
                                        : FontWeight.w600,
                                    decoration: done
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: done
                                        ? AppColors.textSecondary
                                        : null,
                                  ),
                                ),
                                if (subtitle.isNotEmpty)
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ?tag,
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .20,
                            ),
                            child: Text(
                              amount,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 16,
                                color: done
                                    ? AppColors.textSecondary
                                    : AppColors.copperGold,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.edit_outlined, size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
                Semantics(
                  label: done ? 'Vrátit mezi chybějící' : 'Označit nakoupené',
                  child: Transform.scale(
                    scale: 1.3,
                    child: Checkbox(
                      key: ValueKey('shopping-check-${item.id}'),
                      value: done,
                      shape: const CircleBorder(),
                      onChanged: (_) => onToggle(),
                      activeColor: AppColors.success,
                      side: const BorderSide(
                        color: AppColors.copperGold,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Výsledek formuláře položky; [again] = přidat další.
typedef ShoppingItemResult = ({ShoppingDraft draft, bool again});

/// Formulář pro přidání nebo úpravu položky (spodní panel).
Future<ShoppingItemResult?> showShoppingItemSheet(
  BuildContext context, {
  ShoppingItem? item,
}) => showModalBottomSheet<ShoppingItemResult>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => _ItemSheet(item: item),
);

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({this.item});

  final ShoppingItem? item;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _amount = TextEditingController(
    text: widget.item?.quantity == null
        ? ''
        : formatNumber(widget.item!.quantity!),
  );
  late final _unit = TextEditingController(text: widget.item?.unit ?? '');
  late final _note = TextEditingController(text: widget.item?.note ?? '');
  late String? _category = widget.item == null
      ? null
      : categoryOf(widget.item!);

  // Null = fotka nebyla změněna, prázdný řetězec = byla odstraněna.
  String? _photoChange;
  bool _pickingPhoto = false;
  String? get _photo => _photoChange ?? widget.item?.photoBase64;

  Future<void> _pickPhoto(ImageSource source) async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final encoded = await compute(
        encodeShoppingPhoto,
        await picked.readAsBytes(),
      );
      if (!mounted) return;
      if (encoded == null) {
        showMessage(context, 'Fotku se nepodařilo načíst.');
        return;
      }
      setState(() => _photoChange = encoded);
    } catch (_) {
      if (mounted) showMessage(context, 'Fotku se nepodařilo otevřít.');
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _unit.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Kategorie: zvolená ručně, jinak odhad podle názvu.
  String get _effectiveCategory =>
      _category ?? guessCategory(_name.text.trim());

  void _submit({required bool again}) {
    if (_pickingPhoto) return;
    var name = _name.text.trim();
    if (name.isEmpty) return;
    var quantity = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    var unit = _unit.text.trim();
    // „2 kg brambor“ napsané do názvu se rozdělí samo.
    if (widget.item == null && _amount.text.trim().isEmpty && unit.isEmpty) {
      final parsed = parseShoppingText(name);
      if (parsed.name.isNotEmpty) {
        name = parsed.name;
        quantity = parsed.quantity;
        unit = parsed.unit;
      }
    }
    Navigator.of(context).pop((
      draft: ShoppingDraft(
        name: name,
        quantity: quantity != null && quantity > 0 ? quantity : null,
        unit: unit,
        category: _category ?? guessCategory(name),
        note: _note.text.trim(),
        photoBase64: _photoChange,
      ),
      again: again,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.item != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              editing ? 'Upravit položku' : 'Přidat položku',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              autofocus: !editing,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(again: !editing),
              decoration: const InputDecoration(
                labelText: 'Co koupit',
                hintText: 'Např. Mléko, nebo rovnou „2 kg brambor“',
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amount,
                    decoration: const InputDecoration(labelText: 'Množství'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _unit,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Jednotka',
                      hintText: 'g, kg, l, ks…',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final category in ShoppingCategory.all)
                  ChoiceChip(
                    label: Text(ShoppingCategory.label(category)),
                    selected: _effectiveCategory == category,
                    onSelected: (_) => setState(() => _category = category),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Poznámka',
                hintText: 'Např. podle chuti, 31 %, bio',
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            if (decodeShoppingPhoto(_photo) case final bytes?) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  bytes,
                  height: 160,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined),
                ),
              ),
              TextButton.icon(
                onPressed: _pickingPhoto
                    ? null
                    : () => setState(() => _photoChange = ''),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Odstranit fotku'),
              ),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: _pickingPhoto
                      ? null
                      : () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(
                    (_photo ?? '').isEmpty ? 'Přidat fotku' : 'Změnit fotku',
                  ),
                ),
                if (!kIsWeb)
                  OutlinedButton.icon(
                    onPressed: _pickingPhoto
                        ? null
                        : () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Vyfotit'),
                  ),
              ],
            ),
            if (_pickingPhoto) const LinearProgressIndicator(),
            const SizedBox(height: 18),
            Row(
              children: [
                if (!editing)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _pickingPhoto
                          ? null
                          : () => _submit(again: true),
                      child: const Text('Přidat a další'),
                    ),
                  ),
                if (!editing) const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: _pickingPhoto
                        ? null
                        : () => _submit(again: false),
                    child: Text(editing ? 'Uložit' : 'Přidat'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Suroviny receptu přepočtené na [servings] připravené pro nákupní seznam.
List<ShoppingDraft> recipeShoppingDrafts({
  required String title,
  required double recipeServings,
  required double servings,
  required Iterable<({String name, double? quantity, String unit})> ingredients,
}) {
  final factor = recipeServings <= 0 ? 1.0 : servings / recipeServings;
  return [
    for (final i in ingredients)
      ShoppingDraft(
        name: i.name,
        quantity: i.quantity == null ? null : i.quantity! * factor,
        unit: i.unit,
        source: title,
        category: guessCategory(i.name),
      ),
  ];
}
