import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../data/recipe.dart';
import 'hinkulin_chat.dart';
import 'hinkulin_logic.dart';
import 'hinkulin_settings.dart';

/// Obrázek Hinkulína v dané póze. Pózy se jen prolínají (nejsou to snímky
/// animace); v aktivním režimu se celý obrázek velmi jemně pohupuje.
/// Při zapnutém omezení pohybu v systému se nehýbe vůbec.
class HinkulinFigure extends StatefulWidget {
  const HinkulinFigure({
    super.key,
    required this.pose,
    required this.size,
    this.bob = false,
  });

  final HinkulinPose pose;
  final double size;
  final bool bob;

  @override
  State<HinkulinFigure> createState() => _HinkulinFigureState();
}

class _HinkulinFigureState extends State<HinkulinFigure>
    with SingleTickerProviderStateMixin {
  // Dvě jemná zhoupnutí po každé změně pózy, pak klid (šetří baterii).
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  );

  bool get _shouldBob =>
      widget.bob && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(start: true);
  }

  @override
  void didUpdateWidget(HinkulinFigure oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync(start: oldWidget.pose != widget.pose || !oldWidget.bob);
  }

  void _sync({required bool start}) {
    if (!_shouldBob) {
      _bob.stop();
      if (_bob.value != 0) _bob.value = 0;
    } else if (start && !_bob.isAnimating) {
      _bob.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Image.asset(
        widget.pose.asset,
        key: ValueKey(widget.pose),
        width: widget.size,
        height: widget.size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      ),
    );
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _bob,
        builder: (context, child) {
          if (_bob.value == 0) return child!;
          final t = _bob.value * 4 * pi;
          // Kotva je u konce rukojeti (README: 256 × 472 na plátně 512).
          return Transform.rotate(
            angle: sin(t) * 0.035,
            alignment: const Alignment(0, 0.84),
            child: Transform.translate(
              offset: Offset(0, -2 * sin(t * 2).abs()),
              child: child,
            ),
          );
        },
        child: image,
      ),
    );
  }
}

/// Bublina s textem.
class HinkulinBubble extends StatelessWidget {
  const HinkulinBubble({super.key, required this.child, this.onClose});

  final Widget child;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(14, 10, onClose == null ? 14 : 4, 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topLeft,
              child: child,
            ),
          ),
          if (onClose != null)
            IconButton(
              tooltip: 'Schovat Hinkulína na dnešek',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              icon: const Icon(
                Icons.close_rounded,
                color: AppColors.textSecondary,
              ),
              onPressed: onClose,
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ domovská

/// Hinkulín na domovské obrazovce: pozdrav podle části dne a doporučení
/// jednoho skutečného receptu. Nic z toho nevolá AI.
class HinkulinHomeCard extends ConsumerStatefulWidget {
  const HinkulinHomeCard({super.key, required this.recipes});

  final List<Recipe> recipes;

  @override
  ConsumerState<HinkulinHomeCard> createState() => _HinkulinHomeCardState();
}

class _HinkulinHomeCardState extends ConsumerState<HinkulinHomeCard> {
  final _lines = HinkulinLinePicker();
  final _machine = HinkulinMachine();
  late String _line;
  Timer? _ticker;
  DateTime _lastLine = DateTime.now();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _line = _lines.pick(daySlotOf(now).name)!;
    _machine.push(HinkulinEvent.greet, now);
    _ticker = Timer.periodic(const Duration(seconds: 2), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    final settings = ref.read(hinkulinSettingsProvider);
    final now = DateTime.now();
    if (settings.talks && now.difference(_lastLine) >= settings.chatter.pause) {
      _lastLine = now;
      _line = _lines.idleLine(now, jokes: settings.jokes);
    }
    // Překreslení i kvůli vypršení krátké pózy.
    setState(() {});
  }

  void _tap() {
    setState(() => _machine.push(HinkulinEvent.tap, DateTime.now()));
    showHinkulinChat(context);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(hinkulinSettingsProvider);
    final now = DateTime.now();
    if (!settings.visible || settings.hiddenToday(now)) {
      return const SizedBox.shrink();
    }
    final recipe = recommendFor(widget.recipes, now);
    var pose = _machine.pose(now);
    if (pose == HinkulinPose.idle && recipe != null) {
      pose = HinkulinPose.pointLeft;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: HinkulinBubble(
              onClose: () =>
                  ref.read(hinkulinSettingsProvider.notifier).hideForToday(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _line,
                    key: const Key('hinkulin-line'),
                    style: const TextStyle(fontSize: 15, height: 1.3),
                  ),
                  if (recipe != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      recommendIntro(now),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ActionChip(
                      key: const Key('hinkulin-recommend'),
                      avatar: const Icon(
                        Icons.restaurant_menu_rounded,
                        size: 18,
                        color: AppColors.copperGold,
                      ),
                      label: Text(
                        recipe.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () => context.push(Routes.recipe(recipe.id)),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Hinkulín',
            child: GestureDetector(
              key: const Key('hinkulin-home'),
              onTap: _tap,
              child: HinkulinFigure(pose: pose, size: 112, bob: settings.moves),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ recept

/// Malé tlačítko s Hinkulínem do lišty receptu. Otevře chat nad receptem.
class HinkulinRecipeButton extends ConsumerWidget {
  const HinkulinRecipeButton({
    super.key,
    required this.recipe,
    required this.servings,
  });

  final Recipe recipe;
  final double servings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(hinkulinSettingsProvider);
    if (!settings.visible) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Tooltip(
        message: 'Zeptat se Hinkulína',
        child: InkResponse(
          key: const Key('hinkulin-recipe'),
          radius: 24,
          onTap: () =>
              showHinkulinChat(context, recipe: recipe, servings: servings),
          child: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: Color(0x99000000),
              shape: BoxShape.circle,
            ),
            child: ClipOval(
              child: OverflowBox(
                maxWidth: 64,
                maxHeight: 64,
                alignment: const Alignment(0, -0.55),
                child: Image.asset(
                  HinkulinPose.idle.asset,
                  width: 64,
                  height: 64,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ vaření

/// Hinkulín při vaření: reaguje na krok a minutku. Je v toku obsahu
/// (pod ovládáním kroku), takže nic nezakrývá. Časy, teploty ani kroky
/// sám nemění.
class HinkulinCookingStrip extends ConsumerStatefulWidget {
  const HinkulinCookingStrip({
    super.key,
    required this.recipe,
    required this.stepIndex,
    required this.servings,
    required this.timerRunning,
    required this.timerRinging,
  });

  final Recipe recipe;
  final int stepIndex;
  final double servings;
  final bool timerRunning;
  final bool timerRinging;

  @override
  ConsumerState<HinkulinCookingStrip> createState() =>
      _HinkulinCookingStripState();
}

class _HinkulinCookingStripState extends ConsumerState<HinkulinCookingStrip> {
  final _lines = HinkulinLinePicker();
  final _machine = HinkulinMachine();
  late String _line;
  Timer? _expire;

  bool get _last => widget.stepIndex >= widget.recipe.steps.length - 1;

  @override
  void initState() {
    super.initState();
    _line = _lines.pick(_last ? 'posledni_krok' : 'vareni_start')!;
    _syncMachine();
  }

  @override
  void didUpdateWidget(HinkulinCookingStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = DateTime.now();
    if (widget.stepIndex > oldWidget.stepIndex) {
      final event = _last ? HinkulinEvent.lastStep : HinkulinEvent.stepDone;
      _machine.push(event, now);
      _line = _lines.pick(_last ? 'posledni_krok' : 'krok')!;
      _scheduleExpire();
    }
    if (widget.timerRinging && !oldWidget.timerRinging) {
      _line = _lines.pick('minutka_konec')!;
    } else if (widget.timerRunning &&
        !oldWidget.timerRunning &&
        !widget.timerRinging) {
      _line = _lines.pick('minutka')!;
    }
    _syncMachine();
  }

  void _syncMachine() {
    _machine
      ..timerRunning = widget.timerRunning
      ..timerRinging = widget.timerRinging;
  }

  void _scheduleExpire() {
    _expire?.cancel();
    _expire = Timer(_machine.hold, () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _expire?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(hinkulinSettingsProvider);
    if (!settings.visible) return const SizedBox.shrink();
    final pose = _machine.pose(DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Semantics(
            button: true,
            label: 'Zeptat se Hinkulína',
            child: GestureDetector(
              key: const Key('hinkulin-cooking'),
              onTap: () => showHinkulinChat(
                context,
                recipe: widget.recipe,
                servings: widget.servings,
                stepIndex: widget.stepIndex,
              ),
              child: HinkulinFigure(pose: pose, size: 84, bob: settings.moves),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: HinkulinBubble(
              child: Text(
                settings.talks ? _line : 'Ťukni na mě, když budeš chtít radu.',
                style: const TextStyle(fontSize: 16, height: 1.3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
