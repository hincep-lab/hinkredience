// Odkud se berou animace Hinkulína.
//
// 3D Hinkulín (výchozí) je celý přibalený v aplikaci (assets/images).
// Kreslený Hinkulín (44 animací, 27,8 MB) v instalačním balíčku není:
// stáhne se jednou při zapnutí kresleného stylu a uloží se trvale
// v telefonu, takže pak funguje i bez internetu. Každý soubor se ověří
// otiskem SHA-256 z [hinkulinRemoteManifest]. Když stažení selže
// (offline), přehrávač ukáže statický obrázek, takže se nic nerozbije.

import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'hinkulin_cache.dart';
import 'hinkulin_clips.dart';
import 'hinkulin_remote_manifest.dart';

/// Kreslené animace se stahují (nejsou v instalačním balíčku).
const hinkulinRemoteClipsEnabled = true;

/// Adresa, odkud se stahují kreslené animace (statické soubory na GitHub
/// Pages vedle webové verze, mimo složku app/).
const hinkulinRemoteClipsBase =
    'https://hincep-lab.github.io/hinkredience-login/hinkulin/';

abstract class HinkulinClipStore {
  /// Bajty animovaného WebP pro [clip].
  Future<Uint8List> load(HinkulinClip clip);
}

/// Animace přibalené v aplikaci (používají testy a starší sestavení).
class BundledClipStore implements HinkulinClipStore {
  const BundledClipStore([this._bundle]);

  final AssetBundle? _bundle;

  @override
  Future<Uint8List> load(HinkulinClip clip) async {
    final data = await (_bundle ?? rootBundle).load(clip.asset);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
}

/// Stáhne bajty z adresy (v testech se nahradí).
typedef HinkulinFetch = Future<Uint8List> Function(Uri url);

Future<Uint8List> _httpFetch(Uri url) async {
  final res = await http.get(url).timeout(const Duration(seconds: 60));
  if (res.statusCode != 200) {
    throw StateError('Hinkulín: HTTP ${res.statusCode}');
  }
  return res.bodyBytes;
}

/// Ověří, že bajty odpovídají otisku animace [id].
bool hinkulinClipVerified(String id, Uint8List bytes) {
  final expected = hinkulinRemoteManifest[id];
  return expected != null &&
      bytes.length == expected.bytes &&
      sha256.convert(bytes).toString() == expected.sha256;
}

/// Stažení ze serveru s trvalým uložením v telefonu (na webu mezipaměť
/// řeší prohlížeč).
class RemoteCachedClipStore implements HinkulinClipStore {
  RemoteCachedClipStore({
    this.base = hinkulinRemoteClipsBase,
    HinkulinFetch? fetch,
    HinkulinCache? cache,
  }) : _fetch = fetch ?? _httpFetch,
       _cache = cache ?? createHinkulinCache();

  final String base;
  final HinkulinFetch _fetch;
  final HinkulinCache _cache;

  /// Rozpracovaná stažení, aby se jeden soubor nestahoval dvakrát.
  final _pending = <String, Future<Uint8List>>{};

  @override
  Future<Uint8List> load(HinkulinClip clip) => _start(clip.id);

  /// Pozor: úklid nesmí vracet odebranou budoucnost, jinak by
  /// `whenComplete` čekal sám na sebe a stažení by nikdy neskončilo.
  Future<Uint8List> _start(String id) =>
      _pending[id] ??= _load(id).whenComplete(() {
        _pending.remove(id);
      });

  Future<Uint8List> _load(String id) async {
    final name = '$id.webp';
    final cached = await _cache.read(name);
    if (cached != null && hinkulinClipVerified(id, cached)) return cached;
    final bytes = await _fetch(Uri.parse('$base$name'));
    if (!hinkulinClipVerified(id, bytes)) {
      throw StateError('Hinkulín: poškozený soubor $name');
    }
    await _cache.write(name, bytes);
    return bytes;
  }

  /// Má telefon uložené všechny kreslené animace?
  Future<bool> hasAll() async {
    for (final id in hinkulinRemoteManifest.keys) {
      final cached = await _cache.read('$id.webp');
      if (cached == null || !hinkulinClipVerified(id, cached)) return false;
    }
    return true;
  }

  /// Stáhne všechny kreslené animace (už uložené přeskočí).
  /// [onProgress] dostává podíl 0–1. Vrátí false, když se něco nepovedlo.
  Future<bool> prefetchAll({void Function(double progress)? onProgress}) async {
    final ids = hinkulinRemoteManifest.keys.toList();
    var done = 0;
    var ok = true;
    for (final id in ids) {
      try {
        await _start(id);
      } on Object {
        ok = false;
      }
      done++;
      onProgress?.call(done / ids.length);
    }
    return ok;
  }
}

/// Vybere zdroj: kreslené animace se stahují, jinak z balíčku.
class HinkulinClips implements HinkulinClipStore {
  HinkulinClips({
    this.bundled = const BundledClipStore(),
    RemoteCachedClipStore? remote,
    this.remoteEnabled = hinkulinRemoteClipsEnabled,
  }) : _remote = remote; // ignore: prefer_initializing_formals

  final HinkulinClipStore bundled;
  RemoteCachedClipStore? _remote;
  final bool remoteEnabled;

  RemoteCachedClipStore get remote => _remote ??= RemoteCachedClipStore();

  @override
  Future<Uint8List> load(HinkulinClip clip) =>
      remoteEnabled ? remote.load(clip) : bundled.load(clip);
}
