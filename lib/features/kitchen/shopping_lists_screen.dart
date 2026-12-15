import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/kitchen_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/material.dart';
import '../../core/widgets.dart';
import '../../data/kitchen_docs.dart';

/// Záložka Nákupy: přehled pojmenovaných nákupních seznamů.
class ShoppingListsScreen extends ConsumerWidget {
  const ShoppingListsScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = await askShoppingListName(context);
    if (name == null) return;
    final docs = await ref.read(docsRepositoryProvider.future);
    final list = await docs.createShoppingList(name);
    if (context.mounted) context.push(Routes.shoppingList(list.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(shoppingListsProvider);
    final lists = async.value ?? const <ShoppingListSummary>[];

    final samples = <String, List<String>>{};
    for (final item
        in ref.watch(shoppingProvider).value ?? const <ShoppingItem>[]) {
      final id = item.listId;
      if (item.checked || id == null) continue;
      final preview = samples.putIfAbsent(id, () => <String>[]);
      if (preview.length < 3) preview.add(item.name);
    }
    final open = lists.fold<int>(0, (n, l) => n + l.remaining);
    return Scaffold(
      appBar: AppBar(title: const Text('Nákupy')),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () => _create(context, ref),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Nový seznam'),
        ),
      ),
      body: async.isLoading && lists.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : lists.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              children: [
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Image.asset(
                      'assets/images/market.webp',
                      width: 204,
                      height: 174,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Zatím žádný nákupní seznam',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Založ si první seznam nebo v receptu klepni na košík '
                  'vedle Vaříme spolu. Suroviny, které máš doma, můžeš vynechat.',
                  style: TextStyle(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: lists.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index == 0) return _MarketHeader(remaining: open);
                final summary = lists[index - 1];
                return _ListCard(
                  summary: summary,
                  preview: samples[summary.list.id] ?? const [],
                );
              },
            ),
    );
  }
}

class _MarketHeader extends StatelessWidget {
  const _MarketHeader({required this.remaining});
  final int remaining;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      color: AppColors.card,
    ),
    child: Stack(
      children: [
        const Positioned.fill(
          child: Align(
            alignment: Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: .56,
              heightFactor: 1,
              child: Image(
                image: AssetImage('assets/images/market.webp'),
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.card, AppColors.card, Color(0x00281D15)],
                stops: [0, .43, .83],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          child: FractionallySizedBox(
            widthFactor: .63,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Všechny seznamy',
                  style: TextStyle(
                    color: AppColors.copperGold,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  remaining == 0 ? 'Nic nechybí' : 'K nákupu',
                  style: const TextStyle(
                    fontFamily: 'NotoSerifHome',
                    fontWeight: FontWeight.w700,
                    fontSize: 21,
                    height: 1.15,
                  ),
                ),
                if (remaining > 0)
                  Text(
                    itemCountLabel(remaining),
                    style: AppText.script.copyWith(fontSize: 28),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

String itemCountLabel(int n) => switch (n) {
  1 => '1 položka',
  >= 2 && <= 4 => '$n položky',
  _ => '$n položek',
};

class _ListCard extends ConsumerWidget {
  const _ListCard({required this.summary, required this.preview});
  final List<String> preview;

  final ShoppingListSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = summary.list;
    final done = summary.total > 0 && summary.remaining == 0;
    return HkCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      onTap: () => context.push(Routes.shoppingList(list.id)),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (done ? AppColors.success : AppColors.copper).withValues(
                alpha: 0.18,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (summary.total > 0)
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      value:
                          (summary.total - summary.remaining) / summary.total,
                      color: done ? AppColors.success : AppColors.copper,
                      backgroundColor: AppColors.outlineSoft,
                    ),
                  ),
                if (done)
                  const Icon(Icons.check_rounded, color: AppColors.success)
                else if (summary.total == 0)
                  const Icon(
                    Icons.shopping_basket_outlined,
                    color: AppColors.copperGold,
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${summary.remaining}',
                        style: const TextStyle(
                          color: AppColors.copperGold,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  list.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (preview.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      preview.join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    if (list.shared) ...[
                      const Icon(
                        Icons.group_outlined,
                        size: 15,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        remainingLabel(summary.remaining, summary.total),
                        style: TextStyle(
                          color: done
                              ? AppColors.success
                              : AppColors.copperGold,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ShoppingListMenu(list: list),
        ],
      ),
    );
  }
}

/// „Zbývá 5 z 16“, „Vše nakoupeno“, „Prázdný seznam“.
String remainingLabel(int remaining, int total) {
  if (total == 0) return 'Prázdný seznam';
  if (remaining == 0) return 'Vše nakoupeno · ${itemCountLabel(total)}';
  return 'Zbývá koupit $remaining z $total';
}

/// Dialog pro název seznamu. Vrací null po zrušení.
Future<String?> askShoppingListName(
  BuildContext context, {
  String initial = '',
  String title = 'Nový nákupní seznam',
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 120,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Např. Kuře na paprice, Víkend, Drogerie',
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Zrušit'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: const Text('Uložit'),
        ),
      ],
    ),
  );
  final name = result?.trim() ?? '';
  return name.isEmpty ? null : name;
}

/// Nabídka seznamu: přejmenovat, sdílet s rodinou, smazat.
class ShoppingListMenu extends ConsumerWidget {
  const ShoppingListMenu({super.key, required this.list, this.onDeleted});

  final ShoppingList list;
  final VoidCallback? onDeleted;

  Future<void> _select(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    final docs = await ref.read(docsRepositoryProvider.future);
    if (!context.mounted) return;
    switch (action) {
      case 'rename':
        final name = await askShoppingListName(
          context,
          initial: list.name,
          title: 'Přejmenovat seznam',
        );
        if (name != null) {
          await docs.saveShoppingList(list.copyWith(name: name));
        }
      case 'share':
        final household = await ref.read(householdProvider.future);
        if (household == null) {
          if (context.mounted) {
            showMessage(
              context,
              'Nejste v rodině. Rodinu založíte v záložce Více → Rodina.',
            );
          }
          return;
        }
        await docs.saveShoppingList(list.copyWith(householdId: household.id));
        if (context.mounted) {
          showMessage(context, 'Seznam teď vidí celá rodina.');
        }
      case 'unshare':
        await docs.saveShoppingList(list.copyWith(householdId: null));
        if (context.mounted) showMessage(context, 'Seznam je jen váš.');
      case 'delete':
        final ok = await confirm(
          context,
          title: 'Smazat seznam?',
          message: 'Seznam „${list.name}“ se smaže i se všemi položkami.',
          confirmLabel: 'Smazat',
          destructive: true,
        );
        if (!ok) return;
        await docs.deleteShoppingList(list.id);
        onDeleted?.call();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine =
        list.ownerId == null ||
        list.ownerId == ref.watch(sessionProvider.select((s) => s.userId));
    return PopupMenuButton<String>(
      tooltip: 'Možnosti seznamu',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (action) => _select(context, ref, action),
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'rename',
          child: ListTile(
            leading: Icon(Icons.edit_outlined),
            title: Text('Přejmenovat'),
          ),
        ),
        if (mine)
          list.shared
              ? const PopupMenuItem(
                  value: 'unshare',
                  child: ListTile(
                    leading: Icon(Icons.person_outline_rounded),
                    title: Text('Přestat sdílet s rodinou'),
                  ),
                )
              : const PopupMenuItem(
                  value: 'share',
                  child: ListTile(
                    leading: Icon(Icons.group_add_outlined),
                    title: Text('Sdílet s rodinou'),
                  ),
                ),
        if (mine)
          const PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
              ),
              title: Text('Smazat seznam'),
            ),
          ),
      ],
    );
  }
}
