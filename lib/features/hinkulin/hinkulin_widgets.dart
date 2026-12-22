import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/kitchen_providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/material.dart';
import '../../data/recipe.dart';
import 'hinkulin_chat.dart';
import 'hinkulin_clips.dart';
import 'hinkulin_logic.dart';
import 'hinkulin_player.dart';
import 'hinkulin_settings.dart';
import 'hinkulin_voice.dart';

/// Velikost Hinkulína podle displeje: [base] je velikost na běžném
/// telefonu (šířka kolem 400 dp), na menším displeji se zmenší podle
/// [widthShare] šířky a [heightShare] výšky, nikdy pod [min].
double hinkulinSize(
  BuildContext context, {
  required double base,
  double widthShare = 0.4,
  double heightShare = 0.25,
  double min = 84,
}) {
  final screen = MediaQuery.sizeOf(context);
  final fit = [
    base,
    screen.width * widthShare,
    screen.height * heightShare,
  ].reduce((a, b) => a < b ? a : b);
  return fit < min ? min : fit;
}

/// Hinkulín řízený [HinkulinDirector]em: přehraje aktuální animaci
/// a po dohrání jednorázové reakce se vrátí do trvalého stavu.
class HinkulinStage extends ConsumerStatefulWidget {
  const HinkulinStage({super.key, required this.director, required this.size});

  final HinkulinDirector director;
  final double size;

  @override
  ConsumerState<HinkulinStage> createState() => _HinkulinStageState();
}

class _HinkulinStageState extends ConsumerState<HinkulinStage> {
  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(hinkulinSettingsProvider);
    final d = widget.director;
    return HinkulinPlayer(
      clip: d.clip,
      playOnce: settings.portrait && d.playingOneShot,
      take: d.take,
      size: widget.size,
      animate: settings.moves,
      portrait: settings.portrait,
      onFinish: () {
        if (!mounted) return;
        setState(d.finished);
      },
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
  const HinkulinHeroFigure({super.key, this.size = 108});

  final double size;

  @override
  ConsumerState<HinkulinHeroFigure> createState() => _HinkulinHeroFigureState();
}

class _HinkulinHeroFigureState extends ConsumerState<HinkulinHeroFigure> {
  final _random = Random();
  late final _director = HinkulinDirector(random: _random);
  Timer? _ticker;
  DateTime _lastTouch = DateTime.now();

  @override
  void initState() {
    super.initState();
    _director.push(HinkulinEvent.greet);
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    final settings = ref.read(hinkulinSettingsProvider);
    if (!settings.talks || _director.playingOneShot) return;
    final idle = DateTime.now().difference(_lastTouch);
    setState(() {
      if (idle > const Duration(minutes: 3)) {
        _director.sleeping = true;
        return;
      }
      final roll = _random.nextInt(10);
      if (settings.jokes && roll == 0) {
        _director.playClip(
          hinkulinGags[_random.nextInt(hinkulinGags.length)],
          10,
        );
      } else if (roll < 6) {
        _director.push(HinkulinEvent.recommend);
      } else {
        _director.playClip(roll < 8 ? 'wink' : 'idea', 10);
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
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
    return Semantics(
      button: true,
      label: 'Hinkulín – zeptat se nebo poradit',
      child: GestureDetector(
        key: const Key('hinkulin-home'),
        onTap: () {
          _lastTouch = DateTime.now();
          setState(() {
            if (_director.sleeping) {
              _director.sleeping = false;
              _director.playClip('doze_startle', 80);
            } else {
              _director.push(HinkulinEvent.tap);
            }
          });
          showHinkulinChat(context);
        },
        onLongPress: _hide,
        child: HinkulinStage(director: _director, size: widget.size),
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
    final recipe = recommendFor(
      recipes,
      now,
      deals: ref.watch(cookbookDealsProvider),
    );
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
            color: AppColors.text,
            shadows: [Shadow(blurRadius: 10, color: Colors.black)],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ recept

/// Krátké gesto na místě stávající ikony, bez dalšího hlasu a bez smyčky.
/// Nové pořadové číslo přeruší staré gesto i při rychlém odškrtávání.
class HinkulinReaction extends ConsumerStatefulWidget {
  const HinkulinReaction({
    super.key,
    required this.cue,
    required this.size,
    this.fallback,
  });
  final (int, String)? cue;
  final double size;
  final Widget? fallback;

  @override
  ConsumerState<HinkulinReaction> createState() => _HinkulinReactionState();
}

class _HinkulinReactionState extends ConsumerState<HinkulinReaction> {
  (int, String)? _finished;
  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(hinkulinSettingsProvider);
    final cue = widget.cue;
    final fallback =
        widget.fallback ??
        (prefs.visible
            ? Image.asset(
                prefs.portrait
                    ? 'assets/images/portrait-still.webp'
                    : hinkulinStill,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                width: widget.size,
                height: widget.size,
              )
            : const SizedBox.shrink());
    if (cue == null ||
        cue == _finished ||
        !prefs.talks ||
        !prefs.moves ||
        prefs.hiddenToday(DateTime.now()) ||
        MediaQuery.disableAnimationsOf(context)) {
      return fallback;
    }
    return RepaintBoundary(
      child: HinkulinPlayer(
        clip: cue.$2,
        playOnce: true,
        take: cue.$1,
        size: widget.size,
        portrait: prefs.portrait,
        onFinish: () {
          if (mounted && widget.cue == cue) setState(() => _finished = cue);
        },
      ),
    );
  }
}

/// Malé tlačítko s Hinkulínem do lišty receptu. Otevře chat nad receptem.
class HinkulinRecipeButton extends ConsumerWidget {
  const HinkulinRecipeButton({
    super.key,
    required this.recipe,
    required this.servings,
    this.cue,
  });

  final Recipe recipe;
  final double servings;
  final (int, String)? cue;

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
              color: AppColors.card,
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: HinkulinReaction(cue: cue, size: 36),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ vaření

/// Hinkulín při vaření: reaguje na krok (krájí, míchá, solí…), na minutku
/// a na poslední krok. Je v toku obsahu pod ovládáním, takže nic nezakrývá.
/// Časy, teploty ani kroky sám nemění.
class HinkulinCookingStrip extends ConsumerStatefulWidget {
  const HinkulinCookingStrip({
    super.key,
    required this.recipe,
    required this.stepIndex,
    required this.servings,
    required this.timerRunning,
    required this.timerRinging,
    this.muted = false,
  });

  final Recipe recipe;
  final int stepIndex;
  final double servings;
  final bool timerRunning;
  final bool timerRinging;

  /// Ztlumí hlas, když aplikace sama předčítá postup.
  final bool muted;

  @override
  ConsumerState<HinkulinCookingStrip> createState() =>
      _HinkulinCookingStripState();
}

class _HinkulinCookingStripState extends ConsumerState<HinkulinCookingStrip> {
  final _random = Random();
  final _lines = HinkulinLinePicker();
  late final _director = HinkulinDirector(random: _random);
  late String _line;
  HinkulinVoice? _voice;

  /// Řekne hlášku nahlas – jen pevné hlášky (uložené, nic nestojí),
  /// jen v aktivním režimu a ne přes předčítání postupu.
  void _speak() {
    if (widget.muted || !ref.read(hinkulinSettingsProvider).talks) return;
    final line = _line;
    WidgetsBinding.instance.addPostFrameCallback((_) => _voice?.say(line));
  }

  bool get _last => widget.stepIndex >= widget.recipe.steps.length - 1;

  String get _step {
    final steps = widget.recipe.steps;
    if (steps.isEmpty) return '';
    return steps[widget.stepIndex.clamp(0, steps.length - 1)].instruction;
  }

  @override
  void initState() {
    super.initState();
    _director.timerRunning = widget.timerRunning;
    // Obrazovka vaření skládá každý krok znovu, takže sem Hinkulín přijde
    // i uprostřed receptu – pak rovnou reaguje na daný krok.
    if (widget.stepIndex == 0) {
      _line = _lines.pick(_last ? 'posledni_krok' : 'vareni_start')!;
      _director.push(HinkulinEvent.cookingStarted);
    } else {
      _enterStep();
    }
    _voice = ref.read(hinkulinVoiceProvider);
    _speak();
  }

  @override
  void dispose() {
    _voice?.stop();
    super.dispose();
  }

  /// Nový krok: krájí, míchá, solí… podle textu, občas zažertuje.
  void _enterStep() {
    if (_last) {
      _director.push(HinkulinEvent.lastStep);
      _line = _lines.pick('posledni_krok')!;
    } else if (ref.read(hinkulinSettingsProvider).jokes &&
        _random.nextInt(8) == 0) {
      _director.playClip(gagForStep(_step, _random), 40);
      _line = _lines.pick('vtip')!;
    } else {
      _director.push(HinkulinEvent.stepNext, step: _step);
      _line = _lines.pick('krok')!;
    }
  }

  @override
  void didUpdateWidget(HinkulinCookingStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stepIndex != oldWidget.stepIndex) {
      if (widget.stepIndex < oldWidget.stepIndex) {
        _director.push(HinkulinEvent.stepPrevious);
        _line = _lines.pick('krok')!;
      } else {
        _enterStep();
      }
    }
    final before = _line;
    _director.timerRunning = widget.timerRunning;
    if (widget.timerRinging && !oldWidget.timerRinging) {
      _director.push(HinkulinEvent.timerRinging);
      _line = _lines.pick('minutka_konec')!;
    } else if (widget.timerRunning && !oldWidget.timerRunning) {
      _director.push(HinkulinEvent.timerStarted);
      _line = _lines.pick('minutka')!;
    }
    if (widget.muted && !oldWidget.muted) _voice?.stop();
    if (!identical(before, _line) || widget.stepIndex != oldWidget.stepIndex) {
      _speak();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(hinkulinSettingsProvider);
    if (!settings.visible) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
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
              // Při vaření o třetinu větší než dřív (96), ať jsou vidět
              // gesta a mimika; na malém displeji se zmenší.
              child: HinkulinStage(
                director: _director,
                size: hinkulinSize(
                  context,
                  base: 130,
                  widthShare: 0.33,
                  heightShare: 0.17,
                ),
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
