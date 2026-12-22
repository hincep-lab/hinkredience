import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/material.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_clips.dart'
    show hinkulinClips;
import 'package:hinkredience/features/hinkulin/hinkulin_player.dart';

void main() {
  test('Pohyb 3D pózy začíná i končí v klidové poloze', () {
    for (final motion in PoseMotion.values) {
      for (final t in [0.0, 1.0]) {
        final m = poseTransform(motion, t, 120);
        final identity = Matrix4.identity();
        for (var i = 0; i < 16; i++) {
          expect(
            m.storage[i],
            closeTo(identity.storage[i], 1e-9),
            reason: '$motion t=$t',
          );
        }
      }
    }
  });

  test('Pohyb během reakce je znatelný, ale zůstává v rámečku', () {
    for (final motion in PoseMotion.values) {
      var moved = false;
      for (var k = 1; k < 20; k++) {
        final m = poseTransform(motion, k / 20, 120);
        final shift = m.getTranslation();
        expect(shift.x.abs(), lessThan(120 * .1), reason: '$motion');
        expect(shift.y.abs(), lessThan(120 * .1), reason: '$motion');
        if (shift.length > 1 || m.storage[1].abs() > .01) moved = true;
      }
      expect(moved, isTrue, reason: '$motion');
    }
  });

  test('Každá reakce má přiřazený pohyb podle činnosti', () {
    expect(poseMotionFor('chop'), PoseMotion.work);
    expect(poseMotionFor('sad'), PoseMotion.sad);
    expect(poseMotionFor('point_right'), PoseMotion.leanRight);
    expect(poseMotionFor('timer_done'), PoseMotion.ring);
    expect(poseMotionFor('pepper_sneeze'), PoseMotion.surprise);
    expect(poseMotionFor('thumb_up'), PoseMotion.cheer);
    for (final clip in hinkulinClips) {
      expect(PoseMotion.values, contains(poseMotionFor(clip.id)));
    }
  });
}
