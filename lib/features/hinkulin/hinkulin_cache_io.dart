import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Uložené stažené animace v telefonu. Trvalá složka aplikace (ne
/// mezipaměť, kterou by systém mohl smazat), aby kreslený Hinkulín
/// fungoval i bez internetu.
class HinkulinCache {
  HinkulinCache([this._dir]);

  Directory? _dir;

  Future<Directory?> _folder() async {
    try {
      final base = _dir ?? await getApplicationSupportDirectory();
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
