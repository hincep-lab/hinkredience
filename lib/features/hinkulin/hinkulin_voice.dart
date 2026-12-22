import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/providers.dart';
import 'hinkulin_settings.dart';

/// Kde se berou namluvené věty (serverová funkce `hinkulin-voice`).
///
/// Server namluví jen pevné hlášky a názvy receptů – nic jiného (žádné
/// odpovědi AI), takže náklady rostou jen s novými recepty.
abstract class HinkulinVoiceBackend {
  /// Odkaz na zvuk pevné hlášky.
  Future<String> urlForLine(String line);

  /// Odkaz na zvuk s názvem receptu.
  Future<String> urlForRecipe(String recipeId);
}

class SupabaseVoiceBackend implements HinkulinVoiceBackend {
  SupabaseVoiceBackend(this._client);

  final SupabaseClient _client;

  @override
  Future<String> urlForLine(String line) => _ask({'line': line});

  @override
  Future<String> urlForRecipe(String recipeId) => _ask({'recipeId': recipeId});

  Future<String> _ask(Map<String, String> body) async {
    final response = await _client.functions.invoke(
      'hinkulin-voice',
      body: body,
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
  HinkulinVoice(
    this._backend, {
    Future<void> Function(String url)? play,
    DateTime Function() clock = DateTime.now,
  })
    // ignore: prefer_initializing_formals
    : _play = play,
       _clock = clock;

  final HinkulinVoiceBackend _backend;
  final Future<void> Function(String url)? _play;
  AudioPlayer? _player;
  final DateTime Function() _clock;

  /// Odkazy od serveru platí 24 hodin; po 20 hodinách se vyžádá nový, jinak
  /// by dlouho otevřená aplikace druhý den oněměla.
  static const _urlLife = Duration(hours: 20);
  final _urls = <String, (String url, DateTime at)>{};
  int _turn = 0;

  /// Řekne pevnou hlášku. Přeruší, co právě říká.
  Future<void> say(String line) => _speak([('line', line.trim())]);

  /// Řekne úvod doporučení a po něm název receptu.
  Future<void> sayRecipe(String intro, String recipeId) =>
      _speak([('line', intro.trim()), ('recipe', recipeId)]);

  Future<void> _speak(List<(String, String)> parts) async {
    if (parts.any((p) => p.$2.isEmpty)) return;
    final turn = ++_turn;
    try {
      final urls = <String>[];
      for (final (kind, value) in parts) {
        final key = '$kind:$value';
        final known = _urls[key];
        final fresh = known != null && _clock().difference(known.$2) < _urlLife;
        final url = fresh
            ? known.$1
            : await (kind == 'line'
                  ? _backend.urlForLine(value)
                  : _backend.urlForRecipe(value));
        if (!fresh) _urls[key] = (url, _clock());
        if (_urls.length > 300) _urls.remove(_urls.keys.first);
        urls.add(url);
      }
      for (final url in urls) {
        if (turn != _turn) return; // mezitím přišla novější věta
        await _playOne(url, turn);
      }
    } on Object {
      // Bez hlasu je Hinkulín jen textový.
    }
  }

  Future<void> _playOne(String url, int turn) async {
    final play = _play;
    if (play != null) {
      await play(url);
      return;
    }
    final player = _player ??= AudioPlayer();
    await player.stop();
    final done = player.onPlayerComplete.first;
    await player.play(UrlSource(url));
    await done.timeout(const Duration(seconds: 20), onTimeout: () {});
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
