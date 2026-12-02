import 'dart:typed_data';

/// Mezipaměť stažených animací. Na webu ji obstará prohlížeč.
class HinkulinCache {
  Future<Uint8List?> read(String name) async => null;
  Future<void> write(String name, Uint8List bytes) async {}
}

HinkulinCache createHinkulinCache() => HinkulinCache();
