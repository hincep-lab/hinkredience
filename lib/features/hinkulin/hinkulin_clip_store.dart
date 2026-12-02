// Odkud se berou animace Hinkulína.
//
// Teď jsou všechny animace přibalené v aplikaci (fungují offline).
// Pro budoucnost je připravené stahování méně používaných animací až při
// prvním použití s uložením do mezipaměti v telefonu – zatím VYPNUTÉ
// ([hinkulinRemoteClipsEnabled] = false a žádná animace nemá
// [HinkulinClipDelivery.remote]). Když stažení selže (offline), přehrávač
// ukáže statický portrét, takže se nic nerozbije.

import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'hinkulin_cache.dart';
import 'hinkulin_clips.dart';

/// Hlavní vypínač stahování animací podle potřeby. Zatím vypnuto.
const hinkulinRemoteClipsEnabled = false;

/// Adresa, odkud by se stahovaly animace (statické soubory na GitHub
/// Pages vedle webové verze). Použije se jen se zapnutým stahováním.
const hinkulinRemoteClipsBase =
    'https://hincep-lab.github.io/hinkredience-login/hinkulin/';

abstract class HinkulinClipStore {
  /// Bajty animovaného WebP pro [clip].
  Future<Uint8List> load(HinkulinClip clip);
}

/// Animace přibalené v aplikaci.
class BundledClipStore implements HinkulinClipStore {
  const BundledClipStore([this._bundle]);

  final AssetBundle? _bundle;

  @override
  Future<Uint8List> load(HinkulinClip clip) async {
    final data = await (_bundle ?? rootBundle).load(clip.asset);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
}

/// Stažení ze serveru s uložením do mezipaměti v telefonu (na webu
/// mezipaměť řeší prohlížeč). Připravené, zatím se nepoužívá.
class RemoteCachedClipStore implements HinkulinClipStore {
  RemoteCachedClipStore({
    this.base = hinkulinRemoteClipsBase,
    AssetBundle? network,
    HinkulinCache? cache,
  }) : _network = network ?? NetworkAssetBundle(Uri.parse(base)),
       _cache = cache ?? createHinkulinCache();

  final String base;
  final AssetBundle _network;
  final HinkulinCache _cache;

  @override
  Future<Uint8List> load(HinkulinClip clip) async {
    final name = '${clip.id}.webp';
    final cached = await _cache.read(name);
    if (cached != null) return cached;
    final data = await _network.load(name);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    await _cache.write(name, bytes);
    return bytes;
  }
}

/// Vybere zdroj podle způsobu doručení animace.
class HinkulinClips implements HinkulinClipStore {
  HinkulinClips({
    HinkulinClipStore bundled = const BundledClipStore(),
    HinkulinClipStore? remote,
    this.remoteEnabled = hinkulinRemoteClipsEnabled,
  }) : _bundled = bundled,
       _remote = remote;

  final HinkulinClipStore _bundled;
  HinkulinClipStore? _remote;
  final bool remoteEnabled;

  @override
  Future<Uint8List> load(HinkulinClip clip) {
    if (clip.delivery == HinkulinClipDelivery.remote && remoteEnabled) {
      return (_remote ??= RemoteCachedClipStore()).load(clip);
    }
    return _bundled.load(clip);
  }
}
