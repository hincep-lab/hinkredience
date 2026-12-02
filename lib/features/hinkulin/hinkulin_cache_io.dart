import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Mezipaměť stažených animací v telefonu (složka mezipaměti aplikace,
/// systém ji může při nedostatku místa smazat – pak se stáhne znovu).
class HinkulinCache {
  HinkulinCache([this._dir]);

  Directory? _dir;

  Future<Directory?> _folder() async {
    try {
      final base = _dir ?? await getApplicationCacheDirectory();
      final dir = Directory('${base.path}/hinkulin');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      return _dir = base;
    } on Object {
      return null;
    }
  }

  Future<Uint8List?> read(String name) async {
    final base = await _folder();
    if (base == null) return null;
    final file = File('${base.path}/hinkulin/$name');
    return file.existsSync() ? file.readAsBytes() : null;
  }

  Future<void> write(String name, Uint8List bytes) async {
    final base = await _folder();
    if (base == null) return;
    final file = File('${base.path}/hinkulin/$name');
    final part = File('${file.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(file.path);
  }
}

HinkulinCache createHinkulinCache() => HinkulinCache();
