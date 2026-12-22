import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import '../../core/material.dart';
import 'hinkulin_clip_store.dart';
import 'hinkulin_clips.dart';

/// Přehrávač animací Hinkulína z dodaných animovaných WebP.
///
/// Snímky se dekódují postupně (v paměti je vždy jen aktuální snímek),
/// smyčky běží dokola, jednorázové animace se zastaví na posledním snímku
/// a ohlásí [onFinish]. Při omezení pohybu v systému nebo [animate] = false
/// ukáže statický portrét a jednorázové animace hned „dohraje“.
class HinkulinPlayer extends StatefulWidget {
  const HinkulinPlayer({
    super.key,
    required this.clip,
    required this.size,
    this.take = 0,
    this.animate = true,
    this.portrait = false,
    this.backdrop,
    this.playOnce = false,
    this.onFinish,
  });

  /// ID animace z [hinkulinClips].
  final String clip;
  final double size;

  /// Změna čísla spustí animaci znovu od začátku (i stejnou).
  final int take;
  final bool animate;

  /// Stejná výtvarná řada pro všechny reakce včetně kuchyňských úkonů.
  final bool portrait;

  /// Barva plochy pod postavou, když není stejná jako pozadí stránky.
  final Color? backdrop;

  /// Jednorázová odezva v liště i pro klipy, které v galerii běží dokola.
  final bool playOnce;
  final VoidCallback? onFinish;

  /// Odkud se kreslené animace načítají (stažené a uložené v telefonu).
  static HinkulinClipStore store = HinkulinClips();

  @override
  State<HinkulinPlayer> createState() => _HinkulinPlayerState();
}

class _HinkulinPlayerState extends State<HinkulinPlayer>
    with WidgetsBindingObserver {
  /// Několik naposledy použitých animací v paměti (komprimované WebP,
  /// řádově stovky kB každá), aby se při střídání nemusely načítat znovu.
  static final _bytes = <String, Uint8List>{};
  static const _cacheLimit = 6;

  ui.Codec? _codec;
  ui.Image? _frame;
  Timer? _next;
  int _shown = 0;
  int _generation = 0;
  bool _static = false;
  bool _routeVisible = true;
  bool _foreground = true;
  bool _waitingForResume = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground =
        binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncPlayback();
  }

  // Pozastaví i časovač WebP za jinou stránkou nebo na pozadí.
  // Při návratu pokračuje dalším snímkem, bez opakování pozdravu.
  bool get _paused => !_routeVisible || !_foreground;

  void _syncPlayback() {
    if (_paused) {
      if (_next?.isActive ?? false) {
        _next?.cancel();
        _next = null;
        _waitingForResume = true;
      }
    } else if (_waitingForResume) {
      _waitingForResume = false;
      final generation = _generation;
      _next = Timer(Duration.zero, () => _advance(generation));
    }
  }

  HinkulinClip get _clip =>
      hinkulinClipById[widget.clip] ?? hinkulinClipById['idle']!;

  bool get _once => widget.playOnce || !_clip.loop;

  /// Krájení, míchání a další práce trvají 2 s; při kroku receptu se
  /// zopakují dvakrát, aby je člověk u plotny stihl zahlédnout.
  int _rounds(ui.Codec codec) =>
      widget.portrait &&
          codec.frameCount > 1 &&
          poseMotionFor(_clip.id) == PoseMotion.work
      ? 2
      : 1;

  bool get _reduced => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wantStatic = !widget.animate || _reduced;
    _routeVisible = TickerMode.valuesOf(context).enabled;
    if (!_started || wantStatic != _static) {
      _start();
    } else {
      _syncPlayback();
    }
  }

  @override
  void didUpdateWidget(HinkulinPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clip != widget.clip ||
        oldWidget.take != widget.take ||
        oldWidget.portrait != widget.portrait ||
        oldWidget.playOnce != widget.playOnce ||
        oldWidget.animate != widget.animate) {
      _start();
    }
  }

  void _start() {
    _started = true;
    _stop();
    final generation = ++_generation;
    _static = !widget.animate || _reduced;
    if (_static) {
      // Bez pohybu: jednorázová reakce je hned „hotová“.
      if (_once) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && generation == _generation) widget.onFinish?.call();
        });
      }
      // Volá se jen z didChangeDependencies / didUpdateWidget, build přijde.
      return;
    }
    unawaited(_load(generation));
  }

  Future<void> _load(int generation) async {
    final clip = _clip;
    try {
      final asset = chefAsset(clip, portrait: widget.portrait);
      var bytes = _bytes[asset];
      if (bytes == null) {
        bytes = !widget.portrait
            ? await HinkulinPlayer.store.load(clip)
            : Uint8List.sublistView(await rootBundle.load(asset));
        if (!mounted || generation != _generation) return;
        if (_bytes.length >= _cacheLimit) _bytes.remove(_bytes.keys.first);
        _bytes[asset] = bytes;
      }
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: widget.size <= 48 ? 168 : null,
        allowUpscaling: false,
      );
      if (!mounted || generation != _generation) {
        codec.dispose();
        return;
      }
      _codec = codec;
      _shown = 0;
      await _advance(generation);
    } on Object {
      // Poškozený nebo chybějící soubor: zůstane statický portrét.
      if (mounted && generation == _generation) {
        setState(() => _static = true);
        if (_once) widget.onFinish?.call();
      }
    }
  }

  Future<void> _advance(int generation) async {
    final codec = _codec;
    if (codec == null || generation != _generation) return;
    if (_paused) {
      _waitingForResume = true;
      return;
    }
    if (_once && _shown >= codec.frameCount * _rounds(codec)) {
      widget.onFinish?.call();
      return;
    }
    late final ui.FrameInfo info;
    try {
      info = await codec.getNextFrame();
    } on Object {
      if (!mounted || generation != _generation) return;
      _stop();
      setState(() => _static = true);
      if (_once) widget.onFinish?.call();
      return;
    }
    if (!mounted || generation != _generation) {
      info.image.dispose();
      return;
    }
    final old = _frame;
    setState(() => _frame = info.image);
    // Starý snímek může být do dalšího vykreslení ještě na obrazovce.
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    _shown++;
    var wait = info.duration;
    if (codec.frameCount == 1) {
      // Jednosnímková póza musí vydržet celé gesto. Smyčku netřeba dekódovat znovu.
      if (!_once) return;
      wait = Duration(milliseconds: (_clip.duration * 1000).round());
    } else if (wait <= Duration.zero) {
      wait = const Duration(milliseconds: 33);
    }
    if (_paused) {
      _waitingForResume = true;
    } else {
      _next = Timer(wait, () => _advance(generation));
    }
  }

  void _stop() {
    _waitingForResume = false;
    _next?.cancel();
    _next = null;
    _codec?.dispose();
    _codec = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _stop();
    _frame?.dispose();
    super.dispose();
  }

  /// Barva pod nehybným portrétem (pohyblivé pózy řeší [_PosePainter]).
  Color? get _backdrop => widget.portrait ? widget.backdrop : null;
  BlendMode? get _blend => _backdrop == null ? null : BlendMode.lighten;

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final frame = _frame;
    if (_static || frame == null) {
      return Image.asset(
        widget.portrait ? 'assets/images/portrait-still.webp' : hinkulinStill,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        excludeFromSemantics: true,
        color: _backdrop,
        colorBlendMode: _blend,
      );
    }
    final photo = widget.portrait
        ? CustomPaint(size: Size.square(size), painter: _PosePainter(frame))
        : RawImage(
            image: frame,
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          );
    if (!widget.portrait || _codec?.frameCount != 1) return photo;
    final id = _clip.id;
    final steam = const {
      'stir',
      'grill',
      'oven',
      'taste',
      'serve',
      'hot_sauce',
      'delicious',
      'sneak_taste',
    }.contains(id);
    final motion = poseMotionFor(id);
    // Nehybná 3D póza dostane pohyb podle činnosti (krájení, radost,
    // smutek…). Kreslí se jen po dobu reakce a končí v klidové poloze.
    return TweenAnimationBuilder<double>(
      key: ValueKey((_generation, id)),
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: (_clip.duration * 1000).round()),
      builder: (context, t, child) => Transform(
        alignment: Alignment.bottomCenter,
        transform: poseTransform(motion, t, size),
        child: CustomPaint(
          foregroundPainter: _ChefEffect(t, steam: steam),
          child: child,
        ),
      ),
      child: photo,
    );
  }
}

/// 3D pózy mají pevné tmavé pozadí. Kreslí se proto režimem „zesvětlit“:
/// tmavé pozadí zmizí a kolem postavy zůstane to, co je pod ní (fotka na
/// úvodu, plocha chatu, karta).
class _PosePainter extends CustomPainter {
  const _PosePainter(this.image);

  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Offset.zero & size,
    Paint()
      ..blendMode = BlendMode.lighten
      ..filterQuality = FilterQuality.high,
  );

  @override
  bool shouldRepaint(_PosePainter oldDelegate) => oldDelegate.image != image;
}

/// Druh pohybu nehybné 3D pózy.
enum PoseMotion { work, cheer, sad, surprise, ring, lean, leanRight }

PoseMotion poseMotionFor(String clipId) => switch (clipId) {
  'chop' ||
  'stir' ||
  'salt' ||
  'pepper' ||
  'dough' ||
  'flour_cloud' ||
  'grill' => PoseMotion.work,
  'sad' || 'sorry' || 'burnt_toast' => PoseMotion.sad,
  'pepper_sneeze' ||
  'hot_sauce' ||
  'hat_over_eyes' ||
  'doze_startle' ||
  'dropped_tool' ||
  'runaway_tomato' ||
  'butter_escape' ||
  'surprise' => PoseMotion.surprise,
  'timer' || 'timer_done' || 'oven' => PoseMotion.ring,
  'point_left' => PoseMotion.lean,
  'point_right' => PoseMotion.leanRight,
  _ => PoseMotion.cheer,
};

/// Posun, natočení a měřítko pózy v čase [t] (0–1). Na začátku i na konci
/// je vždy výchozí poloha, takže navazující smyčka neposkočí.
Matrix4 poseTransform(PoseMotion motion, double t, double size) {
  final fade = 1 - t;
  final arc = math.sin(math.pi * t);
  double dx = 0, dy = 0, turn = 0, scale = 1;
  switch (motion) {
    case PoseMotion.work:
      // Rytmické pracovní pohyby: krátké přikývnutí v taktu.
      final beat = math.sin(t * math.pi * 8);
      dy = -size * .018 * beat.abs() * arc;
      turn = .025 * beat * arc;
    case PoseMotion.cheer:
      // Radostný poskok s mírným zhoupnutím.
      final hop = math.sin(math.pi * math.min(t * 2.2, 1));
      dy = -size * .06 * hop;
      scale = 1 + .05 * hop;
      turn = .035 * math.sin(t * math.pi * 4) * fade;
    case PoseMotion.sad:
      // Svěšení a pomalý návrat.
      dy = size * .03 * arc;
      turn = -.04 * arc;
      scale = 1 - .03 * arc;
    case PoseMotion.surprise:
      // Leknutí: rychlý výskok a dozvuk.
      final jump = math.sin(math.pi * math.min(t * 3.5, 1));
      dy = -size * .08 * jump;
      turn = .05 * math.sin(t * math.pi * 10) * fade;
    case PoseMotion.ring:
      // Zvonění minutky: rychlé kmitání.
      turn = .06 * math.sin(t * math.pi * 14) * fade * arc;
      dy = -size * .015 * arc;
    case PoseMotion.lean:
      dx = -size * .04 * arc;
      turn = -.04 * arc;
    case PoseMotion.leanRight:
      dx = size * .04 * arc;
      turn = .04 * arc;
  }
  return Matrix4.identity()
    ..translateByDouble(dx, dy, 0, 1)
    ..rotateZ(turn)
    ..scaleByDouble(scale, scale, 1, 1);
}

/// Portrét se nikdy nevrátí ke kreslené variantě, ani při nové neznámé reakci.
String chefAsset(HinkulinClip clip, {required bool portrait}) {
  if (!portrait) return clip.asset;
  final loop = switch (clip.id) {
    'greeting' || 'goodbye' => 'welcome',
    'idle' => 'idle',
    'thinking' || 'waiting' => 'think',
    'sleep' => 'rest',
    'celebrate' || 'excited' => 'joy',
    _ => null,
  };
  if (loop != null) return 'assets/images/portrait-$loop.webp';
  final pose = switch (clip.id) {
    'thumb_up' => 'thumb',
    'point_left' => 'left',
    'point_right' => 'right',
    'point_up' || 'point_down' || 'idea' => 'idea',
    'timer_done' || 'timer' => 'timer',
    'sad' || 'sorry' || 'burnt_toast' => 'sad',
    'pepper_sneeze' ||
    'hot_sauce' ||
    'hat_over_eyes' ||
    'doze_startle' ||
    'dropped_tool' ||
    'runaway_tomato' ||
    'butter_escape' => 'surprise',
    'laugh' || 'pancake_hat' => 'laugh',
    'delicious' || 'sneak_taste' => 'taste',
    'act_normal' => 'wink',
    'flour_cloud' => 'dough',
    'wink' ||
    'chop' ||
    'stir' ||
    'taste' ||
    'salt' ||
    'pepper' ||
    'dough' ||
    'grill' ||
    'oven' ||
    'cookbook' ||
    'serve' ||
    'surprise' => clip.id,
    _ => null,
  };
  return pose == null
      ? 'assets/images/portrait-idle.webp'
      : 'assets/images/chef-$pose.webp';
}

/// Pára nad horkým jídlem, u ostatních gest krátký odlesk mimo obličej.
class _ChefEffect extends CustomPainter {
  const _ChefEffect(this.t, {required this.steam});
  final double t;
  final bool steam;
  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final color = steam ? const Color(0xFFFFEEDC) : const Color(0xFFFFBF56);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = side * (steam ? .012 : .016);
    for (var i = 0; i < 3; i++) {
      final u = (t * 1.6 - i * .2).clamp(0.0, 1.0);
      if (u <= 0 || u >= 1) continue;
      paint.color = color.withValues(
        alpha: math.sin(u * math.pi) * (steam ? .68 : .92),
      );
      if (steam) {
        final x = side * (.19 + .047 * i + math.sin(u * 7 + i) * .024);
        final y = side * (.8 - .33 * u);
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..cubicTo(
              x - side * .05,
              y - side * .04,
              x + side * .05,
              y - side * .09,
              x,
              y - side * .14,
            ),
          paint,
        );
      } else {
        final c = Offset(
          side * (.81 + .052 * i),
          side * (.42 + .11 * i - .13 * u),
        );
        final d = side * .035 * math.sin(math.pi * u);
        canvas.drawLine(c - Offset(0, d), c + Offset(0, d), paint);
        canvas.drawLine(c - Offset(d, 0), c + Offset(d, 0), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ChefEffect oldDelegate) =>
      oldDelegate.t != t || oldDelegate.steam != steam;
}
