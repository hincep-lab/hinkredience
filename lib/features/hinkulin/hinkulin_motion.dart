import 'dart:math';

import 'hinkulin_logic.dart';

/// Posun, natočení a zmáčknutí celého obrázku maskota v jednom okamžiku.
/// Obrázek se nikdy nepřekresluje – hýbe se jen jako celek (README).
class HinkulinMotion {
  const HinkulinMotion({
    this.dx = 0,
    this.dy = 0,
    this.angle = 0,
    this.scaleX = 1,
    this.scaleY = 1,
  });

  /// Posun v násobcích velikosti obrázku (0.01 = 1 % šířky).
  final double dx;
  final double dy;

  /// Natočení v radiánech kolem konce rukojeti.
  final double angle;
  final double scaleX;
  final double scaleY;

  static const rest = HinkulinMotion();

  HinkulinMotion operator +(HinkulinMotion o) => HinkulinMotion(
    dx: dx + o.dx,
    dy: dy + o.dy,
    angle: angle + o.angle,
    scaleX: scaleX * o.scaleX,
    scaleY: scaleY * o.scaleY,
  );
}

/// Délka jednoho kola smyčky pro pózu.
Duration loopDuration(HinkulinPose pose) => switch (pose) {
  HinkulinPose.idle => const Duration(milliseconds: 3200),
  HinkulinPose.wave => const Duration(milliseconds: 1400),
  HinkulinPose.thinking => const Duration(milliseconds: 2600),
  HinkulinPose.timer => const Duration(milliseconds: 2000),
  HinkulinPose.surprised => const Duration(milliseconds: 900),
  HinkulinPose.celebrate => const Duration(milliseconds: 1100),
  HinkulinPose.pointLeft => const Duration(milliseconds: 1800),
  HinkulinPose.thumbsUp ||
  HinkulinPose.ok => const Duration(milliseconds: 1500),
};

/// Pauza mezi koly smyčky (krátká, aby působil živě, ale nežral baterii).
/// Nikdy nulová – v pauze se nevykreslují snímky.
Duration loopPause(HinkulinPose pose) => switch (pose) {
  HinkulinPose.idle => const Duration(milliseconds: 600),
  HinkulinPose.thinking ||
  HinkulinPose.timer => const Duration(milliseconds: 300),
  HinkulinPose.surprised => const Duration(milliseconds: 700),
  _ => const Duration(milliseconds: 900),
};

/// Pohyb ve smyčce podle pózy; [t] je 0…1 v rámci jednoho kola.
HinkulinMotion loopMotion(HinkulinPose pose, double t) {
  final p = t * 2 * pi;
  switch (pose) {
    case HinkulinPose.idle:
      // Dýchání + líné pohupování.
      return HinkulinMotion(
        angle: sin(p) * 0.035,
        dy: -0.006 * (1 - cos(p)),
        scaleY: 1 + 0.022 * sin(p),
        scaleX: 1 - 0.012 * sin(p),
      );
    case HinkulinPose.wave:
      // Mává ruka (snímky), tělo se jen lehce pohupuje.
      return HinkulinMotion(
        angle: sin(p * 2) * 0.025,
        dy: -0.012 * sin(p * 2).abs(),
      );
    case HinkulinPose.thumbsUp || HinkulinPose.ok:
      // Dva veselé poskoky: ve vzduchu se natáhne, při dopadu zmáčkne.
      final hop = sin(p * 2).abs();
      // Dopad uprostřed kola (t = 0,5), na začátku a konci je klid.
      final land = (1 - hop) * (1 - hop) * sin(p).abs();
      return HinkulinMotion(
        dy: -0.06 * hop,
        scaleY: 1 + 0.04 * hop - 0.05 * land,
        scaleX: 1 - 0.03 * hop + 0.04 * land,
      );
    case HinkulinPose.thinking:
      // Pomalé naklánění na stranu, jako když přemýšlí.
      final lean = (1 - cos(p)) / 2;
      return HinkulinMotion(
        angle: -0.07 * lean + 0.015 * sin(p * 2),
        dy: -0.015 * lean,
      );
    case HinkulinPose.pointLeft:
      // Dvakrát „ťukne“ směrem doleva na doporučení.
      final nudge = max(0.0, sin(p * 2));
      return HinkulinMotion(dx: -0.035 * nudge, angle: -0.04 * nudge);
    case HinkulinPose.surprised:
      // Leknutí: poskok a třes, který odezní.
      final fade = 1 - t;
      return HinkulinMotion(
        dx: sin(p * 6) * 0.02 * fade,
        dy: -0.07 * sin(pi * t).clamp(0, 1),
        scaleY: 1 + 0.06 * sin(pi * t),
      );
    case HinkulinPose.timer:
      // Tik-tak.
      final tick = sin(p * 2);
      return HinkulinMotion(angle: 0.06 * tick * tick.abs());
    case HinkulinPose.celebrate:
      // Radostné výskoky s kroucením.
      final hop = sin(p).abs();
      return HinkulinMotion(
        dy: -0.11 * hop,
        angle: sin(p * 2) * 0.1,
        scaleY: 1 + 0.05 * hop,
      );
  }
}

/// Jednorázová reakce při změně pózy nebo ťuknutí; [r] je 0…1.
/// Krátké „pružné“ zmáčknutí a nadskočení.
HinkulinMotion reactMotion(double r) {
  if (r <= 0 || r >= 1) return HinkulinMotion.rest;
  final squash = sin(r * pi) * exp(-3 * r);
  final wobble = sin(r * pi * 3) * (1 - r);
  return HinkulinMotion(
    dy: -0.05 * sin(r * pi),
    scaleX: 1 + 0.10 * squash - 0.03 * wobble,
    scaleY: 1 - 0.08 * squash + 0.04 * wobble,
  );
}
