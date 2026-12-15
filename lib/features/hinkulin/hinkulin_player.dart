import 'dart:async';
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
    this.playOnce = false,
    this.onFinish,
  });

  /// ID animace z [hinkulinClips].
  final String clip;
  final double size;

  /// Změna čísla spustí animaci znovu od začátku (i stejnou).
  final int take;
  final bool animate;

  /// Portrét pro běžné reakce. Speciální pohyby a galerie
  /// nadále používají celý původní katalog animací.
  final bool portrait;

  /// Jednorázová odezva v liště i pro klipy, které v galerii běží dokola.
  final bool playOnce;
  final VoidCallback? onFinish;

  @override
  State<HinkulinPlayer> createState() => _HinkulinPlayerState();
}

class _HinkulinPlayerState extends State<HinkulinPlayer>
    with WidgetsBindingObserver {
  /// Odkud se animace načítají (přibalené / v budoucnu stažené).
  static HinkulinClipStore store = HinkulinClips();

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

  static const _portraits = {
    'idle': 'idle',
    'greeting': 'welcome',
    'thinking': 'think',
    'sleep': 'rest',
    'celebrate': 'joy',
    'excited': 'joy',
    'cookbook': 'think',
    'waiting': 'think',
  };

  Future<void> _load(int generation) async {
    final clip = _clip;
    try {
      final portrait = widget.portrait ? _portraits[clip.id] : null;
      final asset = portrait == null
          ? clip.asset
          : 'assets/images/portrait-$portrait.webp';
      var bytes = _bytes[asset];
      if (bytes == null) {
        bytes = portrait == null
            ? await store.load(clip)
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
    if (_once && _shown >= codec.frameCount) {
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
    old?.dispose();
    _shown++;
    var wait = info.duration;
    if (wait <= Duration.zero) wait = const Duration(milliseconds: 33);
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
      );
    }
    return RawImage(
      image: frame,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );
  }
}
