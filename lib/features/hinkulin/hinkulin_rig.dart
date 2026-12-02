// Vrstvy rukou Hinkulína (vygenerováno z podkladů, rozdělené beze změny kresby).
// Souřadnice jsou na plátně 512 × 512 px.

import 'dart:math';

import 'hinkulin_logic.dart';

enum RigMotion { wave, pump, tick, marks }

class RigPart {
  const RigPart(
    this.asset,
    this.box,
    this.pivot,
    this.motion, {
    this.amp = 0,
    this.rot = 0,
    this.freq = 1,
    this.phase = 0,
  });
  final String asset;

  /// left, top, right, bottom
  final List<double> box;
  final List<double> pivot;
  final RigMotion motion;

  /// wave/tick: stupně; pump: posun v násobcích plátna.
  final double amp;

  /// pump: natočení ve stupních.
  final double rot;
  final double freq;
  final double phase;
}

class PoseRig {
  const PoseRig(this.base, this.parts);
  final String base;
  final List<RigPart> parts;
}

const hinkulinRigs = <HinkulinPose, PoseRig>{
  HinkulinPose.idle: PoseRig('assets/hinkulin/rig/idle__base.webp', [
    RigPart(
      'assets/hinkulin/rig/idle__ruka_l.webp',
      [120.0, 305.0, 214.0, 392.0],
      [206.0, 342.0],
      RigMotion.wave,
      amp: 9.0,
      phase: 0.0,
    ),
    RigPart(
      'assets/hinkulin/rig/idle__ruka_p.webp',
      [298.0, 305.0, 392.0, 392.0],
      [306.0, 342.0],
      RigMotion.wave,
      amp: -9.0,
      phase: 0.5,
    ),
  ]),
  HinkulinPose.wave: PoseRig('assets/hinkulin/rig/wave__base.webp', [
    RigPart(
      'assets/hinkulin/rig/wave__ruka.webp',
      [128.0, 184.0, 226.0, 290.0],
      [192.0, 284.0],
      RigMotion.wave,
      amp: 18.0,
      freq: 2.0,
    ),
    RigPart(
      'assets/hinkulin/rig/wave__carky.webp',
      [100.0, 150.0, 175.0, 214.0],
      [192.0, 284.0],
      RigMotion.marks,
      freq: 2.0,
    ),
  ]),
  HinkulinPose.thumbsUp: PoseRig('assets/hinkulin/rig/thumbs_up__base.webp', [
    RigPart(
      'assets/hinkulin/rig/thumbs_up__palec.webp',
      [140.0, 190.0, 242.0, 316.0],
      [228.0, 300.0],
      RigMotion.pump,
      amp: 0.005,
      rot: 8.0,
      freq: 2.0,
    ),
  ]),
  HinkulinPose.pointLeft: PoseRig('assets/hinkulin/rig/point_left__base.webp', [
    RigPart(
      'assets/hinkulin/rig/point_left__ukazovak.webp',
      [76.0, 236.0, 206.0, 316.0],
      [200.0, 288.0],
      RigMotion.wave,
      amp: -7.0,
      freq: 2.0,
    ),
    RigPart(
      'assets/hinkulin/rig/point_left__carky.webp',
      [96.0, 166.0, 170.0, 222.0],
      [150.0, 215.0],
      RigMotion.marks,
      freq: 2.0,
    ),
  ]),
  HinkulinPose.ok: PoseRig('assets/hinkulin/rig/ok__base.webp', [
    RigPart(
      'assets/hinkulin/rig/ok__ok.webp',
      [156.0, 206.0, 252.0, 310.0],
      [240.0, 300.0],
      RigMotion.wave,
      amp: 10.0,
      freq: 2.0,
    ),
    RigPart(
      'assets/hinkulin/rig/ok__palec.webp',
      [296.0, 278.0, 362.0, 360.0],
      [312.0, 348.0],
      RigMotion.pump,
      amp: 0.004,
      rot: 7.0,
      freq: 2.0,
      phase: 0.25,
    ),
    RigPart(
      'assets/hinkulin/rig/ok__carky.webp',
      [150.0, 150.0, 220.0, 214.0],
      [240.0, 300.0],
      RigMotion.marks,
      freq: 2.0,
    ),
  ]),
  HinkulinPose.timer: PoseRig('assets/hinkulin/rig/timer__base.webp', [
    RigPart(
      'assets/hinkulin/rig/timer__stopky.webp',
      [320.0, 196.0, 456.0, 360.0],
      [400.0, 345.0],
      RigMotion.tick,
      amp: 6.0,
      freq: 2.0,
    ),
  ]),
  HinkulinPose.celebrate: PoseRig('assets/hinkulin/rig/celebrate__base.webp', [
    RigPart(
      'assets/hinkulin/rig/celebrate__pest_l.webp',
      [150.0, 140.0, 240.0, 222.0],
      [222.0, 220.0],
      RigMotion.pump,
      amp: 0.004,
      rot: 10.0,
      freq: 2.0,
    ),
    RigPart(
      'assets/hinkulin/rig/celebrate__carky_l.webp',
      [120.0, 96.0, 210.0, 160.0],
      [222.0, 220.0],
      RigMotion.marks,
      freq: 2.0,
    ),
    RigPart(
      'assets/hinkulin/rig/celebrate__carky_p.webp',
      [410.0, 100.0, 496.0, 170.0],
      [404.0, 220.0],
      RigMotion.marks,
      freq: 2.0,
      phase: 0.5,
    ),
  ]),
};

/// Stav jedné vrstvy v čase [t] (0…1 v rámci kola rukou).
class RigPose {
  const RigPose({
    this.angle = 0,
    this.dy = 0,
    this.opacity = 1,
    this.scale = 1,
  });

  /// Natočení v radiánech kolem [RigPart.pivot].
  final double angle;

  /// Svislý posun v pixelech plátna 512.
  final double dy;
  final double opacity;
  final double scale;
}

/// Délka jednoho kola pohybu rukou.
const rigCycle = Duration(milliseconds: 1600);

RigPose rigPoseAt(RigPart part, double t) {
  final x = sin(2 * pi * (t * part.freq + part.phase));
  const deg = pi / 180;
  return switch (part.motion) {
    RigMotion.wave => RigPose(angle: part.amp * x * deg),
    RigMotion.pump => RigPose(
      dy: -part.amp * 512 * max(0, x),
      angle: part.rot * x * deg,
    ),
    RigMotion.tick => RigPose(angle: part.amp * x * x.abs() * deg),
    RigMotion.marks => RigPose(
      opacity: 0.35 + 0.65 * x.abs(),
      scale: 0.85 + 0.2 * x.abs(),
    ),
  };
}
