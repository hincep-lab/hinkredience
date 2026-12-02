import 'dart:async';
import 'dart:math';

import '../../core/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../data/recipe.dart';
import 'hinkulin_chat.dart';
import 'hinkulin_logic.dart';
import 'hinkulin_motion.dart';
import 'hinkulin_rig.dart';
import 'hinkulin_settings.dart';

/// Animovaný Hinkulín. Každá póza má vlastní pohyb celého obrázku
/// (dýchání, mávání, poskoky, přemýšlení, tik-tak, leknutí, oslava),
/// při změně pózy nebo ťuknutí pružně poskočí. Obrázky se nepřekreslují
/// a pózy se nepřehrávají jako video – jen se prolnou.
///
/// Smyčka běží po kolech s krátkými pauzami (šetří baterii). Při zapnutém
/// omezení pohybu v systému nebo [animate] = false stojí, jen reaguje.
class HinkulinFigure extends StatefulWidget {
  const HinkulinFigure({
    super.key,
    required this.pose,
    required this.size,
    this.animate = false,
  });

  final HinkulinPose pose;
  final double size;
  final bool animate;

  @override
  State<HinkulinFigure> createState() => _HinkulinFigureState();
}

class _HinkulinFigureState extends State<HinkulinFigure>
    with TickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: loopDuration(widget.pose),
  )..addStatusListener(_onLoopStatus);

  late final AnimationController _react = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  // Ruce: dvě kola, krátká pauza v klidové poloze, znovu.
  late final AnimationController _hands = AnimationController(
    vsync: this,
    duration: rigCycle * 2,
  )..addStatusListener(_onHandsStatus);

  Timer? _pause;
  Timer? _handsPause;
  int _waveVariant = 0;
  final _random = Random();

  /// Mávání hraje snímky dvakrát dokola, ostatní pózy dvě kola rukou.
  void _setHandsDuration() {
    if (widget.pose == HinkulinPose.wave) {
      _waveVariant = _random.nextInt(waveVariants);
      _hands.duration = waveFrameTime * (waveFrames * 2);
      for (var i = 0; i < waveFrames; i++) {
        precacheImage(AssetImage(waveFrame(_waveVariant, i)), context);
      }
    } else {
      _hands.duration = rigCycle * 2;
    }
  }

  bool get _reduced => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  bool get _looping => widget.animate && !_reduced;

  bool _handsReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_handsReady) {
      _handsReady = true;
      _setHandsDuration();
    }
    _syncLoop();
  }

  @override
  void didUpdateWidget(HinkulinFigure oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose) {
      _loop.duration = loopDuration(widget.pose);
      _loop.stop();
      _loop.value = 0;
      _pause?.cancel();
      _hands.stop();
      _hands.value = 0;
      _handsPause?.cancel();
      _setHandsDuration();
      _bounce();
    }
    _syncLoop();
  }

  void _syncLoop() {
    if (!_looping) {
      _pause?.cancel();
      _handsPause?.cancel();
      _loop.stop();
      _hands.stop();
      if (_loop.value != 0) _loop.value = 0;
      if (_hands.value != 0) _hands.value = 0;
      return;
    }
    if (!_loop.isAnimating && !(_pause?.isActive ?? false)) {
      _loop.forward(from: 0);
    }
    final rigged =
        hinkulinRigs.containsKey(widget.pose) ||
        widget.pose == HinkulinPose.wave;
    if (rigged && !_hands.isAnimating && !(_handsPause?.isActive ?? false)) {
      _hands.forward(from: 0);
    }
  }

  void _onHandsStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    _hands.value = 0;
    _handsPause?.cancel();
    _handsPause = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _syncLoop();
    });
  }

  void _onLoopStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    _loop.value = 0;
    _pause?.cancel();
    final pause = loopPause(widget.pose);
    if (pause == Duration.zero) {
      _syncLoop();
    } else {
      _pause = Timer(pause, () {
        if (mounted) _syncLoop();
      });
    }
  }

  void _bounce() {
    if (_reduced) return;
    _react.forward(from: 0);
  }

  @override
  void dispose() {
    _pause?.cancel();
    _handsPause?.cancel();
    _loop.dispose();
    _react.dispose();
    _hands.dispose();
    super.dispose();
  }

  /// Póza složená z vrstev (tělo + ruce), které se hýbou samostatně.
  Widget _rigged(PoseRig rig, double size) {
    final k = size / 512;
    Widget picture(String asset) => Image.asset(
      asset,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
    Widget placePart(RigPart part, double t) {
      final b = part.box;
      final w = b[2] - b[0];
      final h = b[3] - b[1];
      final m = rigPoseAt(part, t);
      return Positioned(
        left: b[0] * k,
        top: (b[1] + m.dy) * k,
        width: w * k,
        height: h * k,
        child: Opacity(
          opacity: m.opacity.clamp(0, 1),
          child: Transform.rotate(
            angle: m.angle,
            alignment: FractionalOffset(
              (part.pivot[0] - b[0]) / w,
              (part.pivot[1] - b[1]) / h,
            ),
            child: Transform.scale(scale: m.scale, child: picture(part.asset)),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _hands,
      builder: (context, _) {
        final t = (_hands.value * 2) % 1;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Image.asset(
                rig.base,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
            ),
            for (final part in rig.parts) placePart(part, t),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final rig = _looping ? hinkulinRigs[widget.pose] : null;
    final waving = _looping && widget.pose == HinkulinPose.wave;
    final image = AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: waving
          ? SizedBox(
              key: const ValueKey('wave-frames'),
              width: size,
              height: size,
              child: AnimatedBuilder(
                animation: _hands,
                builder: (context, _) => Image.asset(
                  waveFrame(
                    _waveVariant,
                    (_hands.value * waveFrames * 2).floor() % waveFrames,
                  ),
                  width: size,
                  height: size,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              ),
            )
          : rig == null
          ? Image.asset(
              widget.pose.asset,
              key: ValueKey(widget.pose),
              width: size,
              height: size,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            )
          : SizedBox(
              key: ValueKey('rig-${widget.pose.name}'),
              width: size,
              height: size,
              child: _rigged(rig, size),
            ),
    );
    return Listener(
      // Ťuknutí = pružné poskočení (samotnou akci řeší rodič).
      onPointerDown: (_) => _bounce(),
      child: SizedBox(
        width: size,
        height: size,
        child: AnimatedBuilder(
          animation: Listenable.merge([_loop, _react]),
          builder: (context, child) {
            if (_loop.value == 0 && _react.value == 0) return child!;
            final m =
                loopMotion(widget.pose, _loop.value) +
                reactMotion(_react.value);
            // Kotva je u konce rukojeti (README: 256 × 472 na plátně 512).
            const anchor = Alignment(0, 0.84);
            return Transform.translate(
              offset: Offset(m.dx * size, m.dy * size),
              child: Transform.rotate(
                angle: m.angle,
                alignment: anchor,
                child: Transform(
                  alignment: anchor,
                  transform: Matrix4.diagonal3Values(m.scaleX, m.scaleY, 1),
                  child: child,
                ),
              ),
            );
          },
          child: image,
        ),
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

/// Hinkulín vedle pozdravu na domovské obrazovce. Nemění výšku hlavičky,
/// takže nic neodsouvá. Ťuknutí otevře chat, podržení ho schová na dnešek.
class HinkulinHeroFigure extends ConsumerStatefulWidget {
  const HinkulinHeroFigure({super.key, this.size = 104});

  final double size;

  @override
  ConsumerState<HinkulinHeroFigure> createState() => _HinkulinHeroFigureState();
}

class _HinkulinHeroFigureState extends ConsumerState<HinkulinHeroFigure> {
  final _machine = HinkulinMachine();
  Timer? _expire;
  Timer? _point;

  @override
  void initState() {
    super.initState();
    _push(HinkulinEvent.greet);
    // V aktivním režimu občas ukáže na doporučený recept pod pozdravem.
    _point = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted && ref.read(hinkulinSettingsProvider).talks) {
        _push(HinkulinEvent.recommend);
      }
    });
  }

  void _push(HinkulinEvent event) {
    setState(() => _machine.push(event, DateTime.now()));
    _expire?.cancel();
    _expire = Timer(_machine.hold, () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _expire?.cancel();
    _point?.cancel();
    super.dispose();
  }

  Future<void> _hide() async {
    await ref.read(hinkulinSettingsProvider.notifier).hideForToday();
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('Hinkulín se dnes schoval. Zítra je zpátky.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(hinkulinSettingsProvider);
    if (!settings.visible || settings.hiddenToday(DateTime.now())) {
      return const SizedBox.shrink();
    }
    final pose = _machine.pose(DateTime.now());
    return Semantics(
      button: true,
      label: 'Hinkulín – zeptat se nebo poradit',
      child: GestureDetector(
        key: const Key('hinkulin-home'),
        onTap: () {
          _push(HinkulinEvent.tap);
          showHinkulinChat(context);
        },
        onLongPress: _hide,
        child: HinkulinFigure(
          pose: pose,
          size: widget.size,
          animate: settings.moves,
        ),
      ),
    );
  }
}

/// Doporučení jednoho skutečného receptu podle části dne pod pozdravem.
/// Nevolá AI. V tichém a vypnutém režimu se neukazuje.
class HinkulinHeroTip extends ConsumerWidget {
  const HinkulinHeroTip({super.key, required this.recipes});

  final List<Recipe> recipes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(hinkulinSettingsProvider);
    final now = DateTime.now();
    if (!settings.talks || settings.hiddenToday(now)) {
      return const SizedBox.shrink();
    }
    final recipe = recommendFor(recipes, now);
    if (recipe == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: InkWell(
        key: const Key('hinkulin-recommend'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(Routes.recipe(recipe.id)),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${recommendIntro(now)} '),
              TextSpan(
                text: '${recipe.title} ›',
                style: const TextStyle(
                  color: AppColors.copperGold,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.white,
            shadows: [Shadow(blurRadius: 10, color: Colors.black)],
          ),
        ),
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
              child: HinkulinFigure(
                pose: pose,
                size: 84,
                animate: settings.moves,
              ),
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
