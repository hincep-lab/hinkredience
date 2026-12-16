import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_cache.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_clip_store.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_clips.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_remote_manifest.dart';

/// Mezipaměť v paměti (místo souborů v telefonu).
class _MemoryCache implements HinkulinCache {
  final files = <String, Uint8List>{};
  @override
  Future<Uint8List?> read(String name) async => files[name];
  @override
  Future<void> write(String name, Uint8List bytes) async => files[name] = bytes;
}

void main() {
  test('kreslené animace nejsou v instalačním balíčku', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('assets/hinkulin/anim/'), isFalse);
    expect(pubspec.contains('    - assets/hinkulin/\n'), isTrue);
  });

  test('otisky v manifestu odpovídají všem 44 souborům', () {
    expect(hinkulinRemoteManifest.length, 44);
    var total = 0;
    for (final clip in hinkulinClips) {
      final bytes = File(clip.asset).readAsBytesSync();
      final entry = hinkulinRemoteManifest[clip.id]!;
      expect(bytes.length, entry.bytes, reason: clip.id);
      expect(sha256.convert(bytes).toString(), entry.sha256, reason: clip.id);
      total += bytes.length;
    }
    expect(total, hinkulinRemoteTotalBytes);
  });

  test('stažení se ověří, uloží a pak funguje bez internetu', () async {
    final cache = _MemoryCache();
    var online = true;
    var calls = 0;
    final store = RemoteCachedClipStore(
      cache: cache,
      fetch: (url) async {
        calls++;
        if (!online) throw const SocketException('offline');
        final id = url.pathSegments.last.replaceAll('.webp', '');
        return File('assets/hinkulin/anim/$id.webp').readAsBytesSync();
      },
    );
    expect(await store.hasAll(), isFalse);
    final progress = <double>[];
    expect(await store.prefetchAll(onProgress: progress.add), isTrue);
    expect(progress.last, 1.0);
    expect(calls, 44);
    expect(await store.hasAll(), isTrue);

    online = false;
    final clip = hinkulinClips.first;
    final bytes = await store.load(clip);
    expect(hinkulinClipVerified(clip.id, bytes), isTrue);
    expect(calls, 44, reason: 'bez dalšího stahování');
  });

  test('poškozený soubor se neuloží a stažení ohlásí chybu', () async {
    final cache = _MemoryCache();
    final store = RemoteCachedClipStore(
      cache: cache,
      fetch: (url) async => Uint8List.fromList([1, 2, 3]),
    );
    await expectLater(store.load(hinkulinClips.first), throwsStateError);
    expect(cache.files, isEmpty);
    expect(await store.prefetchAll(), isFalse);
  });

  test('souběžné načtení stejné animace stáhne soubor jen jednou', () async {
    var calls = 0;
    final store = RemoteCachedClipStore(
      cache: _MemoryCache(),
      fetch: (url) async {
        calls++;
        final id = url.pathSegments.last.replaceAll('.webp', '');
        return File('assets/hinkulin/anim/$id.webp').readAsBytesSync();
      },
    );
    final clip = hinkulinClips.first;
    final results = await Future.wait([store.load(clip), store.load(clip)]);
    expect(calls, 1);
    expect(results[0], same(results[1]));
  });
}
