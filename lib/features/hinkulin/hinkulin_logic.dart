import 'dart:math';

import '../../core/kitchen_math.dart';
import '../../data/recipe.dart';
import 'hinkulin_lines.dart';

/// Pózy Hinkulína (každá je samostatný obrázek, ne snímek animace).
enum HinkulinPose {
  idle,
  wave,
  thumbsUp,
  thinking,
  pointLeft,
  surprised,
  ok,
  timer,
  celebrate;

  String get asset =>
      'assets/hinkulin/${switch (this) {
        HinkulinPose.thumbsUp => 'thumbs_up',
        HinkulinPose.pointLeft => 'point_left',
        _ => name,
      }}.webp';
}

/// Režim maskota v nastavení.
enum HinkulinMode {
  /// Ukazuje se, sám od sebe mluví a jemně se pohupuje.
  active('Aktivní'),

  /// Ukazuje se, ale mluví jen po ťuknutí a nehýbe se.
  quiet('Tichý'),

  /// Nikde se neukazuje.
  off('Vypnutý');

  const HinkulinMode(this.label);
  final String label;
}

/// Jak často Hinkulín sám od sebe něco řekne.
enum HinkulinChatter {
  often('Často', Duration(minutes: 1)),
  sometimes('Občas', Duration(minutes: 5)),
  rarely('Zřídka', Duration(minutes: 20));

  const HinkulinChatter(this.label, this.pause);
  final String label;

  /// Nejkratší pauza mezi dvěma hláškami, které řekne sám.
  final Duration pause;
}

/// Část dne pro pozdravy a doporučení.
enum DaySlot { rano, dopoledne, poledne, odpoledne, vecer, noc }

DaySlot daySlotOf(DateTime time) {
  final h = time.hour;
  if (h >= 5 && h < 9) return DaySlot.rano;
  if (h >= 9 && h < 11) return DaySlot.dopoledne;
  if (h >= 11 && h < 14) return DaySlot.poledne;
  if (h >= 14 && h < 17) return DaySlot.odpoledne;
  if (h >= 17 && h < 22) return DaySlot.vecer;
  return DaySlot.noc;
}

/// Roční období podle data (jen pro texty, ne pro grafiku).
String? seasonOf(DateTime time) {
  final m = time.month;
  final d = time.day;
  if (m == 12 && d >= 1 && d <= 26) return 'vanoce';
  if (m == 12 || m <= 2) return 'zima';
  if (m >= 6 && m <= 8) return 'leto';
  if (m >= 9 && m <= 11) return 'podzim';
  return null;
}

/// Ručně vyvolaná nebo situační akce maskota.
enum HinkulinEvent {
  /// Uživatel ťukl na maskota.
  tap,

  /// Pozdrav při otevření.
  greet,

  /// Doporučení receptu.
  recommend,

  /// Uživatel přešel na další krok.
  stepDone,

  /// Poslední krok postupu.
  lastStep,

  /// Vaření je dokončené (uživatel sám zvolil Dokončit).
  finished,

  /// Běží minutka.
  timerRunning,

  /// Minutka dozvonila – upozornění má nejvyšší prioritu.
  timerRinging,

  /// Čekáme na odpověď AI.
  thinking,

  /// AI nebo síť selhala.
  error,
}

/// Póza pro událost.
HinkulinPose poseFor(HinkulinEvent event) => switch (event) {
  HinkulinEvent.tap => HinkulinPose.wave,
  HinkulinEvent.greet => HinkulinPose.wave,
  HinkulinEvent.recommend => HinkulinPose.pointLeft,
  HinkulinEvent.stepDone => HinkulinPose.thumbsUp,
  HinkulinEvent.lastStep => HinkulinPose.ok,
  HinkulinEvent.finished => HinkulinPose.celebrate,
  HinkulinEvent.timerRunning => HinkulinPose.timer,
  HinkulinEvent.timerRinging => HinkulinPose.surprised,
  HinkulinEvent.thinking => HinkulinPose.thinking,
  HinkulinEvent.error => HinkulinPose.surprised,
};

/// Priorita: upozornění > ruční akce > čekání na AI > trvalé stavy.
int priorityOf(HinkulinEvent event) => switch (event) {
  HinkulinEvent.timerRinging => 100,
  HinkulinEvent.error => 90,
  HinkulinEvent.tap => 80,
  HinkulinEvent.thinking => 70,
  HinkulinEvent.finished => 60,
  HinkulinEvent.lastStep => 50,
  HinkulinEvent.stepDone => 40,
  HinkulinEvent.recommend => 30,
  HinkulinEvent.greet => 20,
  HinkulinEvent.timerRunning => 10,
};

/// Stavový automat: drží krátkodobé události s prioritou a vrací pózu.
///
/// Trvalé stavy (běžící / zvonící minutka, čekání na AI) se zadávají
/// přímo, krátké reakce ([push]) po [hold] vyprší.
class HinkulinMachine {
  HinkulinMachine({this.hold = const Duration(seconds: 4)});

  final Duration hold;
  HinkulinEvent? _event;
  DateTime? _since;

  bool timerRunning = false;
  bool timerRinging = false;
  bool thinking = false;

  /// Krátká reakce. Nižší priorita nepřebije vyšší, dokud ta nevyprší.
  void push(HinkulinEvent event, DateTime now) {
    final current = activeEvent(now);
    if (current != null && priorityOf(current) > priorityOf(event)) return;
    _event = event;
    _since = now;
  }

  HinkulinEvent? activeEvent(DateTime now) {
    final since = _since;
    if (_event == null || since == null) return null;
    if (now.difference(since) >= hold) {
      _event = null;
      _since = null;
      return null;
    }
    return _event;
  }

  /// Událost, která právě určuje pózu (nebo `null` = výchozí).
  HinkulinEvent? winner(DateTime now) {
    final candidates = <HinkulinEvent>[
      ?activeEvent(now),
      if (timerRinging) HinkulinEvent.timerRinging,
      if (thinking) HinkulinEvent.thinking,
      if (timerRunning) HinkulinEvent.timerRunning,
    ];
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => priorityOf(b).compareTo(priorityOf(a)));
    return candidates.first;
  }

  HinkulinPose pose(DateTime now) {
    final event = winner(now);
    return event == null ? HinkulinPose.idle : poseFor(event);
  }
}

/// Vybírá hlášky tak, aby se neopakovaly hned po sobě.
class HinkulinLinePicker {
  HinkulinLinePicker({Random? random, this.memory = 12})
    : _random = random ?? Random();

  final Random _random;
  final int memory;
  final _recent = <String>[];

  /// Hláška ze situace [key]; když situace neexistuje, vrátí `null`.
  String? pick(String key) {
    final lines = hinkulinLines[key];
    if (lines == null || lines.isEmpty) return null;
    final fresh = [
      for (final l in lines)
        if (!_recent.contains(l)) l,
    ];
    final pool = fresh.isEmpty ? lines : fresh;
    final line = pool[_random.nextInt(pool.length)];
    _recent.add(line);
    if (_recent.length > memory) _recent.removeAt(0);
    return line;
  }

  /// Volná hláška podle času: pozdrav, tip, vtip nebo sezónní.
  String idleLine(DateTime now, {bool jokes = true}) {
    final roll = _random.nextInt(10);
    final season = seasonOf(now);
    if (roll < 4) return pick(daySlotOf(now).name)!;
    if (roll < 6) return pick('tip')!;
    if (roll < 8 && jokes) return pick('vtip')!;
    if (season != null) return pick(season)!;
    return pick('recept')!;
  }
}

bool _hasAny(String text, List<String> words) {
  final t = text.toLowerCase();
  return words.any(t.contains);
}

bool _sweet(Recipe r) =>
    _hasAny(r.category, ['sladk', 'dezert', 'pečivo', 'těst']) ||
    r.tags.any((t) => _hasAny(t, ['sladk', 'dezert', 'snídan']));

bool _main(Recipe r) =>
    !_sweet(r) && !_hasAny(r.category, ['přílohy', 'omáčky', 'zavař']);

/// Doporučí jeden recept podle části dne. Výběr je stálý po celou část
/// dne (stejný seed), takže doporučení „neposkakuje“ při každém překreslení.
Recipe? recommendFor(List<Recipe> recipes, DateTime now) {
  final usable = [
    for (final r in recipes)
      if (!r.isDeleted) r,
  ];
  if (usable.isEmpty) return null;
  final slot = daySlotOf(now);
  bool quick(Recipe r, int limit) =>
      r.totalMinutes > 0 && r.totalMinutes <= limit;
  final preferred = [
    for (final r in usable)
      if (switch (slot) {
        DaySlot.rano => _sweet(r) || quick(r, 25),
        DaySlot.dopoledne || DaySlot.poledne => _main(r),
        DaySlot.odpoledne => _sweet(r),
        DaySlot.vecer =>
          _main(r) && (r.totalMinutes == 0 || r.totalMinutes <= 60),
        DaySlot.noc => quick(r, 20) || _sweet(r),
      })
        r,
  ];
  final pool = preferred.isEmpty ? usable : preferred;
  pool.sort((a, b) => a.id.compareTo(b.id));
  final seed = now.year * 10000 + now.month * 100 + now.day;
  return pool[Random(seed * 10 + slot.index).nextInt(pool.length)];
}

/// Úvod doporučení podle části dne.
String recommendIntro(DateTime now) => switch (daySlotOf(now)) {
  DaySlot.rano => 'Na ráno bych dal:',
  DaySlot.dopoledne || DaySlot.poledne => 'K obědu bych dal:',
  DaySlot.odpoledne => 'Ke kávě by se hodilo:',
  DaySlot.vecer => 'K večeři bych dal:',
  DaySlot.noc => 'Na noční mlsání:',
};

/// Kontext pro AI: jen otevřený recept, porce a krok (README Hinkulína).
String hinkulinContext({Recipe? recipe, double? servings, int? stepIndex}) {
  if (recipe == null) return '';
  final parts = <String>['Otevřený recept: ${recipe.title}.'];
  if (servings != null) {
    parts.add('Množství: ${yieldLabel(servings, recipe.yieldUnit)}.');
  }
  final steps = recipe.steps;
  if (stepIndex != null && steps.isNotEmpty) {
    final i = stepIndex.clamp(0, steps.length - 1);
    parts.add(
      'Uživatel je u kroku ${i + 1} z ${steps.length}: ${steps[i].instruction}',
    );
  }
  return parts.join(' ');
}

/// Pravidla pro AI, která se přidávají ke každé otázce na Hinkulína.
const hinkulinRules =
    'Odpovídej jako Hinkulín, veselá česká vařečka s kuchařskou čepicí: '
    'tykej, buď stručný (nejvýš 4 věty), vtipný, ale věcně přesný. '
    'Neměň nastavené časy ani teploty, nepotvrzuj, že je jídlo hotové nebo '
    'propečené, a recept nepřepisuj – když navrhuješ úpravu, vrať ji jako '
    'návrh, který si uživatel sám potvrdí.';
