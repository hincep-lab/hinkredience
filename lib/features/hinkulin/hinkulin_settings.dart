import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'hinkulin_logic.dart';

/// Nastavení maskota. Ukládá se jen v telefonu (SharedPreferences),
/// nesynchronizuje se a neovlivňuje recepty ani rodinné sdílení.
class HinkulinSettings {
  const HinkulinSettings({
    this.mode = HinkulinMode.active,
    this.chatter = HinkulinChatter.sometimes,
    this.jokes = true,
    this.useAi = true,
    this.motion = true,
    this.portrait = true,
    this.voice = true,
    this.hiddenOn,
  });

  final HinkulinMode mode;
  final HinkulinChatter chatter;

  /// Vtípky mezi hláškami.
  final bool jokes;

  /// Ťuknutí otevře chat s AI (jen když jsou AI funkce zapnuté).
  final bool useAi;

  /// Animace (dýchání, mávání, poskoky…). Vypnutím se šetří baterie.
  final bool motion;
  final bool portrait;

  /// Mluví nahlas (hlas „Jan“ ze Speko).
  final bool voice;

  /// Den (yyyy-mm-dd), kdy uživatel maskota na domovské obrazovce schoval.
  final String? hiddenOn;

  bool get visible => mode != HinkulinMode.off;
  bool get talks => mode == HinkulinMode.active;
  bool get moves => visible && motion;

  bool hiddenToday(DateTime now) => hiddenOn == dayKey(now);

  static String dayKey(DateTime now) =>
      '${now.year}-${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';

  HinkulinSettings copyWith({
    HinkulinMode? mode,
    HinkulinChatter? chatter,
    bool? jokes,
    bool? useAi,
    bool? motion,
    bool? portrait,
    bool? voice,
    String? hiddenOn,
    bool clearHidden = false,
  }) => HinkulinSettings(
    mode: mode ?? this.mode,
    chatter: chatter ?? this.chatter,
    jokes: jokes ?? this.jokes,
    useAi: useAi ?? this.useAi,
    motion: motion ?? this.motion,
    portrait: portrait ?? this.portrait,
    voice: voice ?? this.voice,
    hiddenOn: clearHidden ? null : hiddenOn ?? this.hiddenOn,
  );
}

class HinkulinSettingsController extends Notifier<HinkulinSettings> {
  static const _mode = 'hinkulin.mode';
  static const _chatter = 'hinkulin.chatter';
  static const _jokes = 'hinkulin.jokes';
  static const _ai = 'hinkulin.ai';
  static const _motion = 'hinkulin.motion';
  static const _portrait = 'hinkulin.portrait';
  static const _voice = 'hinkulin.voice';
  static const _hidden = 'hinkulin.hidden_on';

  @override
  HinkulinSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    T byName<T extends Enum>(List<T> values, String? name, T fallback) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      return fallback;
    }

    return HinkulinSettings(
      mode: byName(
        HinkulinMode.values,
        prefs.getString(_mode),
        HinkulinMode.active,
      ),
      chatter: byName(
        HinkulinChatter.values,
        prefs.getString(_chatter),
        HinkulinChatter.sometimes,
      ),
      jokes: prefs.getBool(_jokes) ?? true,
      useAi: prefs.getBool(_ai) ?? true,
      motion: prefs.getBool(_motion) ?? true,
      portrait: prefs.getBool(_portrait) ?? true,
      voice: prefs.getBool(_voice) ?? true,
      hiddenOn: prefs.getString(_hidden),
    );
  }

  Future<void> update(HinkulinSettings next) async {
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_mode, next.mode.name);
    await prefs.setString(_chatter, next.chatter.name);
    await prefs.setBool(_jokes, next.jokes);
    await prefs.setBool(_ai, next.useAi);
    await prefs.setBool(_motion, next.motion);
    await prefs.setBool(_portrait, next.portrait);
    await prefs.setBool(_voice, next.voice);
    final hidden = next.hiddenOn;
    if (hidden == null) {
      await prefs.remove(_hidden);
    } else {
      await prefs.setString(_hidden, hidden);
    }
  }

  /// Schová maskota z domovské obrazovky do konce dne.
  Future<void> hideForToday() =>
      update(state.copyWith(hiddenOn: HinkulinSettings.dayKey(DateTime.now())));
}

final hinkulinSettingsProvider =
    NotifierProvider<HinkulinSettingsController, HinkulinSettings>(
      HinkulinSettingsController.new,
    );
