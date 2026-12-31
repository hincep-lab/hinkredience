import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/kitchen_providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/cook_timer.dart';
import '../../core/material.dart';
import '../../core/quick_timers.dart';

/// Kostra hlavních záložek se spodní navigací (Domů, Recepty, Nákup,
/// Plán, Více). Oblíbené a Štítky jsou filtry v Receptech. Nad navigací se ukáže
/// doběhnutá minutka, ať jste na kterékoli záložce.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.shell, required this.branchKeys});

  final StatefulNavigationShell shell;
  final List<GlobalKey<NavigatorState>> branchKeys;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  /// Dříve otevřené záložky: Zpět vrací na předchozí záložku a z jiné
  /// než Domů nejpozději na Domů. Zavření vyžaduje potvrzení.
  final _tabs = <int>[];
  bool _handlingBack = false;

  StatefulNavigationShell get shell => widget.shell;

  void _select(int index) {
    final current = shell.currentIndex;
    if (index != current) {
      _tabs
        ..remove(current)
        ..add(current);
    }
    shell.goBranch(
      index,
      // Opětovné klepnutí na aktivní záložku vrátí na její začátek.
      initialLocation: index == current,
    );
  }

  Future<void> _back() async {
    if (_handlingBack) return;
    _handlingBack = true;
    try {
      final current = shell.currentIndex;
      // go_router má vlastní navigátor pro každou záložku. Při systémovém
      // gestu musí kořenová trasa nejprve předat Zpět aktivnímu navigátoru.
      // maybePop respektuje jeho PopScope (hledání, kategorie, filtry),
      // i když záložka obsahuje jen jedinou stránku.
      final handled =
          await widget.branchKeys[current].currentState?.maybePop() ?? false;
      if (!mounted || handled || current != shell.currentIndex) return;
      if (current != 0) {
        _tabs.remove(current);
        final previous = _tabs.isNotEmpty ? _tabs.removeLast() : 0;
        shell.goBranch(previous);
        setState(() {});
        return;
      }

      // Na čisté úvodní obrazovce appku nikdy neukončí náhodné gesto.
      final exit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Ukončit HINKredience?'),
          content: const Text('Chceš odejít z aplikace?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Zůstat'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Ukončit'),
            ),
          ],
        ),
      );
      if (mounted && exit == true) await SystemNavigator.pop();
    } finally {
      _handlingBack = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(quickTimersProvider);
    final ringing = ref.read(quickTimersProvider.notifier).ringing();
    // Na webu řídí Zpět prohlížeč (záložky jsou v adrese).
    // Na Androidu drží kořenová trasa gesto Zpět ve Flutteru i tehdy,
    // když vnořený navigátor nemá další stránku v historii.
    return PopScope(
      canPop: kIsWeb,
      onPopInvokedWithResult: (didPop, _) {
        if (!kIsWeb && !didPop) _back();
      },
      child: _scaffold(context, ringing),
    );
  }

  Widget _scaffold(BuildContext context, List<CookTimer> ringing) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final timer in ringing)
            Material(
              color: AppColors.copper,
              child: InkWell(
                onTap: () => context.push(Routes.timer),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.alarm_rounded,
                        color: AppColors.onAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Doběhlo: ${timer.label}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.onAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.onAccent,
                        ),
                        onPressed: () =>
                            ref.read(quickTimersProvider.notifier).stop(timer),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          HkBottomNav(
            currentIndex: shell.currentIndex,
            onSelected: _select,
            remaining: ref.watch(
              shoppingProvider.select(
                (items) =>
                    items.value?.where((item) => !item.checked).length ?? 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon, this.activeIcon);

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

const _navItems = [
  _NavItem('Domů', Icons.home_outlined, Icons.home_rounded),
  _NavItem(
    'Recepty',
    Icons.restaurant_menu_rounded,
    Icons.restaurant_menu_rounded,
  ),
  _NavItem('Nákup', Icons.shopping_cart_outlined, Icons.shopping_cart_rounded),
  _NavItem('Plán', Icons.calendar_month_outlined, Icons.calendar_month_rounded),
  _NavItem('Více', Icons.menu_rounded, Icons.menu_open_rounded),
];

/// Spodní lišta: pět položek, aktivní oranžová.
/// Popisky se na úzkých telefonech zmenší, dotyková plocha zůstává
/// na celou šířku položky a aspoň 56 bodů na výšku.
class HkBottomNav extends StatelessWidget {
  const HkBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    this.remaining = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final int remaining;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.backgroundSecondary,
        border: Border(top: BorderSide(color: AppColors.outlineSoft)),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: SizedBox(
          height:
              64 +
              (MediaQuery.textScalerOf(context).scale(11.5) - 11.5).clamp(
                    0,
                    20,
                  ) *
                  1.25,
          child: Row(
            children: [
              for (final (index, item) in _navItems.indexed)
                Expanded(
                  child: _NavButton(
                    item: item,
                    remaining: index == 2 ? remaining : 0,
                    selected: index == currentIndex,
                    onTap: () => onSelected(index),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.remaining,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final int remaining;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.copper : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: remaining == 0 ? item.label : '${item.label}, zbývá $remaining',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: selected ? AppColors.accentTint : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Badge(
                  isLabelVisible: remaining > 0,
                  label: Text(remaining > 99 ? '99+' : '$remaining'),
                  backgroundColor: AppColors.copper,
                  textColor: AppColors.onAccent,
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    color: color,
                    size: 23,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected
                        ? AppColors.copper
                        : AppColors.textSecondary,
                    fontSize: 11.5,
                    height: 1.05,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
