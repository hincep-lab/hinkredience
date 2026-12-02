import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/providers.dart';
import 'hinkulin_settings.dart';

/// Kde se berou namluvené věty (serverová funkce `hinkulin-voice`).
abstract class HinkulinVoiceBackend {
  /// Vrátí odkaz na zvuk pro [text].
  Future<String> urlFor(String text);
}

class SupabaseVoiceBackend implements HinkulinVoiceBackend {
  SupabaseVoiceBackend(this._client);

  final SupabaseClient _client;

  @override
  Future<String> urlFor(String text) async {
    final response = await _client.functions.invoke(
      'hinkulin-voice',
      body: {'text': text},
    );
    final data = response.data;
    final url = data is Map ? data['url'] : null;
    if (url is! String || url.isEmpty) {
      throw StateError('Hlas není k dispozici.');
    }
    return url;
  }
}

/// Přehrávač Hinkulínova hlasu („Jan“ ze Speko).
///
/// Každou větu namluví server jen jednou, odkazy si navíc pamatuje i
/// aplikace. Když hlas nejde (offline, limit, chyba), Hinkulín jen píše –
/// nic dalšího se nerozbije.
class HinkulinVoice {
  HinkulinVoice(this._backend, {Future<void> Function(String url)? play})
    : _play = play;

  final HinkulinVoiceBackend _backend;
  final Future<void> Function(String url)? _play;
  AudioPlayer? _player;
  final _urls = <String, String>{};
  int _turn = 0;

  /// Řekne [text]. Přeruší, co právě říká.
  Future<void> say(String text) async {
    final line = text.trim();
    if (line.isEmpty) return;
    final turn = ++_turn;
    try {
      final url = _urls[line] ?? await _backend.urlFor(line);
      _urls[line] = url;
      if (_urls.length > 200) _urls.remove(_urls.keys.first);
      if (turn != _turn) return; // mezitím přišla novější věta
      final play = _play;
      if (play != null) {
        await play(url);
        return;
      }
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.play(UrlSource(url));
    } on Object {
      // Bez hlasu je Hinkulín jen textový.
    }
  }

  /// Ztiší ho.
  Future<void> stop() async {
    _turn++;
    try {
      await _player?.stop();
    } on Object {
      // nic
    }
  }

  Future<void> dispose() async {
    _turn++;
    final player = _player;
    _player = null;
    await player?.dispose();
  }
}

/// Hlas, nebo `null`, když je vypnutý v nastavení Hinkulína, chybí
/// připojení nebo přihlášení.
final hinkulinVoiceProvider = Provider<HinkulinVoice?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final settings = ref.watch(hinkulinSettingsProvider);
  if (client == null || !settings.visible || !settings.voice) return null;
  if (!ref.watch(sessionProvider).isSignedIn) return null;
  final voice = HinkulinVoice(SupabaseVoiceBackend(client));
  ref.onDispose(voice.dispose);
  return voice;
});
