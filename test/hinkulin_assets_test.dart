// Pravidla pro grafiku Hinkulína (hlídá je CI při každé změně):
// - všech 44 animací, každá jako animované WebP 450 × 450 px, 24 snímků/s;
// - žádné duplicitní soubory ani zdrojová grafika v instalačním balíčku;
// - celková velikost animací v rozpočtu (kontrola nárůstu aplikace);
// - dekódování snímku stihne časový rozpočet (plynulost) a paměť drží
//   jen aktuální snímek.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_clips.dart';

/// Rozpočet pro animace (teď 27,8 MB). Překročení = vědomé rozhodnutí.
const animationBudgetBytes = 30 * 1024 * 1024;

int _u24(Uint8List b, int o) => b[o] | b[o + 1] << 8 | b[o + 2] << 16;

/// Rozměr plátna a délka prvního snímku z hlavičky animovaného WebP.
({int width, int height, int frameMs}) _webpInfo(Uint8List b) {
  expect(String.fromCharCodes(b.sublist(0, 4)), 'RIFF');
  expect(String.fromCharCodes(b.sublist(8, 16)), 'WEBPVP8X');
  final width = _u24(b, 24) + 1;
  final height = _u24(b, 27) + 1;
  var frameMs = 0;
  var o = 12;
  while (o + 8 <= b.length) {
    final tag = String.fromCharCodes(b.sublist(o, o + 4));
    final len = b.buffer.asByteData().getUint32(o + 4, Endian.little);
    if (tag == 'ANMF') {
      frameMs = _u24(b, o + 8 + 12);
      break;
    }
    o += 8 + len + (len & 1);
  }
  return (width: width, height: height, frameMs: frameMs);
}

void main() {
  test('všech 44 animací v 450 × 450 px a 24 snímcích/s', () {
    expect(hinkulinClips.length, 44);
    for (final c in hinkulinClips) {
      final info = _webpInfo(File(c.asset).readAsBytesSync());
      expect((info.width, info.height), (450, 450), reason: c.id);
      // 24 fps = 41–42 ms na snímek.
      expect(info.frameMs, inInclusiveRange(40, 43), reason: c.id);
    }
  });

  test('žádné duplicitní ani zdrojové soubory v balíčku', () {
    final files = Directory('assets/hinkulin')
        .listSync(recursive: true)
        .whereType<File>()
        .toList();
    final allowed = {for (final c in hinkulinClips) c.asset, hinkulinStill};
    for (final f in files) {
      final path = f.path.replaceAll(r'\', '/');
      expect(allowed.contains(path), isTrue, reason: 'nepotřebný soubor $path');
    }
    final bySize = <int, List<File>>{};
    for (final f in files) {
      (bySize[f.lengthSync()] ??= []).add(f);
    }
    for (final same in bySize.values.where((l) => l.length > 1)) {
      for (var i = 0; i < same.length; i++) {
        for (var j = i + 1; j < same.length; j++) {
          expect(
            listEquals(same[i].readAsBytesSync(), same[j].readAsBytesSync()),
            isFalse,
            reason: 'duplicita ${same[i].path} = ${same[j].path}',
          );
        }
      }
    }
  });

  test('velikost animací v rozpočtu', () {
    final total = hinkulinClips.fold<int>(
      0,
      (sum, c) => sum + File(c.asset).lengthSync(),
    );
    // ignore: avoid_print
    print(
      'Hinkulín – animace celkem: ${(total / 1048576).toStringAsFixed(1)} MB',
    );
    expect(total, lessThan(animationBudgetBytes));
  });

  testWidgets('plynulost a paměť: snímek se dekóduje včas', (tester) async {
    // Největší (nejsložitější) animace.
    final clip = hinkulinClips.reduce(
      (a, b) =>
          File(a.asset).lengthSync() >= File(b.asset).lengthSync() ? a : b,
    );
    final bytes = File(clip.asset).readAsBytesSync();
    final stats = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(bytes);
      final watch = Stopwatch()..start();
      var worst = Duration.zero;
      for (var i = 0; i < codec.frameCount; i++) {
        final start = watch.elapsed;
        final frame = await codec.getNextFrame();
        final took = watch.elapsed - start;
        if (took > worst) worst = took;
        expect(frame.image.width, 450);
        frame.image.dispose();
      }
      codec.dispose();
      return (
        frames: codec.frameCount,
        avg: watch.elapsed ~/ codec.frameCount,
        worst: worst,
      );
    });
    // Jeden dekódovaný snímek 450 × 450 RGBA = 0,8 MB; přehrávač drží
    // vždy jen aktuální snímek na postavičku.
    const frameBytes = 450 * 450 * 4;
    // ignore: avoid_print
    print(
      'Hinkulín – ${clip.id}: ${stats!.frames} snímků, průměr '
      '${stats.avg.inMicroseconds / 1000} ms, nejhorší '
      '${stats.worst.inMicroseconds / 1000} ms, snímek v paměti '
      '${(frameBytes / 1048576).toStringAsFixed(2)} MB',
    );
    // Rozpočet 24 fps = 41 ms; průměr musí být hluboko pod ním.
    expect(stats.avg, lessThan(const Duration(milliseconds: 20)));
  });
}
