import 'dart:math';

import '../../core/best_buy.dart' show PriceOffer;
import '../../core/kitchen_math.dart';
import '../../core/recipe_groups.dart' show groupOf;
import '../../core/sale_dishes.dart' show DishOnSale, compareDishes;
import '../../core/stores.dart' show chainById;
import '../../data/recipe.dart';
import 'hinkulin_lines.dart';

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

/// Situace, na které Hinkulín reaguje animací.
enum HinkulinEvent {
  greet,
  tap,
  recommend,
  stepNext,
  stepPrevious,
  lastStep,
  cookingStarted,
  finished,
  timerStarted,
  timerRinging,
  thinking,
  answered,
  proposal,
  error,
  tip,
  joke,
}

/// Priorita jednorázových animací: upozornění > chyba > ruční akce > ostatní.
int priorityOf(HinkulinEvent event) => switch (event) {
  HinkulinEvent.timerRinging => 100,
  HinkulinEvent.error => 90,
  HinkulinEvent.tap || HinkulinEvent.joke || HinkulinEvent.tip => 80,
  HinkulinEvent.thinking => 70,
  HinkulinEvent.answered || HinkulinEvent.proposal => 65,
  HinkulinEvent.finished => 60,
  HinkulinEvent.lastStep => 50,
  HinkulinEvent.stepNext || HinkulinEvent.stepPrevious => 40,
  HinkulinEvent.cookingStarted || HinkulinEvent.timerStarted => 35,
  HinkulinEvent.recommend => 30,
  HinkulinEvent.greet => 20,
};

/// Gagy z balíčku – spouštějí se jen občas a jen se zapnutými vtípky.
const hinkulinGags = [
  'hat_over_eyes',
  'dropped_tool',
  'act_normal',
  'sneak_taste',
  'doze_startle',
];

/// Animace pro konkrétní krok podle jeho textu (krájení, míchání, sůl…).
/// Když krok nic nepozná, vrátí `null`.
String? clipForStep(String instruction) {
  final t = instruction.toLowerCase();
  bool has(List<String> words) => words.any(t.contains);
  if (has(['palačin', 'lívan'])) return 'stir';
  if (has(['nakrájej', 'krájej', 'nakrájí', 'nasekej', 'pokrájej'])) {
    return 'chop';
  }
  if (has(['opepř', 'pepř'])) return 'pepper';
  if (has(['osol', 'osolí', 'sůl', 'solí'])) return 'salt';
  if (has(['těsto', 'hněť', 'zadělej', 'vypracuj'])) return 'dough';
  if (has(['gril'])) return 'grill';
  if (has(['troub', 'upeč', 'zapéc', 'zapeč', 'péct', 'vypeč'])) return 'oven';
  if (has(['ochutnej', 'dochuť', 'ochuť'])) return 'taste';
  if (has(['míchej', 'zamíchej', 'promíchej', 'vmíchej', 'rozmíchej'])) {
    return 'stir';
  }
  return null;
}

/// Gag, který k danému kroku sedí (jen se zapnutými vtípky a vzácně).
String gagForStep(String instruction, Random random) {
  final t = instruction.toLowerCase();
  bool has(List<String> words) => words.any(t.contains);
  final pool = <String>[
    if (has(['krájej', 'nakrájej', 'rajč'])) 'runaway_tomato',
    if (has(['těsto', 'mouk'])) 'flour_cloud',
    if (has(['másl'])) 'butter_escape',
    if (has(['pepř'])) 'pepper_sneeze',
    if (has(['ochutnej', 'omáčk'])) 'hot_sauce',
    if (has(['topink', 'troub', 'upeč'])) 'burnt_toast',
    if (has(['palačin'])) 'pancake_hat',
  ];
  final options = pool.isEmpty ? hinkulinGags : pool;
  return options[random.nextInt(options.length)];
}

/// Vybírá animaci: jednorázové reakce s prioritou nad trvalým stavem
/// (minutka, čekání na AI, klid). Po dohrání reakce se vrátí do stavu.
class HinkulinDirector {
  HinkulinDirector({Random? random}) : _random = random ?? Random();

  final Random _random;
  String? _oneShot;
  int _oneShotPriority = 0;

  /// Počítadlo spuštění – přehrávač podle něj pozná, že má začít znovu,
  /// i když jde o stejnou animaci.
  int take = 0;

  bool timerRunning = false;
  bool waiting = false;
  bool sleeping = false;

  /// Trvalý stav (smyčka).
  String get base {
    if (timerRunning) return 'timer';
    if (waiting) return 'waiting';
    if (sleeping) return 'sleep';
    return 'idle';
  }

  /// Animace, která se má právě přehrávat.
  String get clip => _oneShot ?? base;

  bool get playingOneShot => _oneShot != null;

  /// Přehraje konkrétní animaci jako reakci.
  bool playClip(String id, int priority) {
    if (_oneShot != null && _oneShotPriority > priority) return false;
    _oneShot = id;
    _oneShotPriority = priority;
    sleeping = false;
    take++;
    return true;
  }

  /// Reakce na událost. Vrací `false`, když ji přebila důležitější.
  bool push(HinkulinEvent event, {String? step}) =>
      playClip(clipFor(event, step: step), priorityOf(event));

  /// Jednorázová animace doběhla.
  void finished() {
    if (_oneShot == null) return;
    _oneShot = null;
    _oneShotPriority = 0;
    take++;
  }

  String clipFor(HinkulinEvent event, {String? step}) => switch (event) {
    HinkulinEvent.greet => 'greeting',
    HinkulinEvent.tap => _random.nextBool() ? 'wink' : 'laugh',
    HinkulinEvent.recommend => 'point_left',
    HinkulinEvent.stepNext =>
      (step == null ? null : clipForStep(step)) ?? 'point_right',
    HinkulinEvent.stepPrevious => 'point_left',
    HinkulinEvent.lastStep => 'serve',
    HinkulinEvent.cookingStarted => 'excited',
    HinkulinEvent.finished => 'celebrate',
    HinkulinEvent.timerStarted => 'thumb_up',
    HinkulinEvent.timerRinging => 'timer_done',
    HinkulinEvent.thinking => 'thinking',
    HinkulinEvent.answered => 'thumb_up',
    HinkulinEvent.proposal => 'idea',
    HinkulinEvent.error => 'sorry',
    HinkulinEvent.tip => 'idea',
    HinkulinEvent.joke => 'laugh',
  };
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

/// Dezert, koláč, buchta… (těstoviny ani chleba sem nepatří).
bool _sweet(Recipe r) =>
    groupOf(r).id == 'sladka' ||
    r.tags.any((t) => _hasAny(t, ['sladk', 'dezert']));

/// Skupiny receptů, které jsou samy oběd nebo večeře. Marinády, dipy,
/// omáčky, přílohy, lahůdky ani pečivo se jako jídlo nedoporučují.
const _mainGroups = {
  'hovezi',
  'veprove',
  'drubez',
  'ryby',
  'polevky',
  'testoviny',
  'bezmasa',
  'dietni',
};

/// Na noční mlsání jen něco malého (ne kvásek ani kotlety).
const _snacks = {'snidane', 'lahudky', 'sladka'};

bool _main(Recipe r) => _mainGroups.contains(groupOf(r).id);

/// Jen doplněk k jídlu – nedoporučí se ani jako nouzové řešení.
bool _extra(Recipe r) =>
    const {'marinady', 'dipy', 'omacky'}.contains(groupOf(r).id);

/// Snídaně: štítek „snídaně“, vaječná jídla, nebo typické snídaňové jídlo
/// v názvu (omeleta, palačinky, kaše, toast…). Polévky a masová jídla ne.
bool _breakfast(Recipe r) {
  final group = groupOf(r).id;
  if (_extra(r)) return false;
  if (group == 'snidane') return true;
  if (r.tags.any((t) => _hasAny(t, ['snídan']))) return true;
  if (_hasAny(r.category, ['vaječn'])) return true;
  if (!const {'sladka', 'bezmasa', 'lahudky'}.contains(group)) return false;
  final title = foldText(r.title);
  return const [
    'omelet',
    'vejce',
    'vajic',
    'michan',
    'palacin',
    'livan',
    'vafl',
    'kase',
    'toast',
    'chleb',
    'pomazank',
    'jogurt',
    'ovesn',
    'musli',
    'granol',
    'croissant',
    'rohlik',
    'smoothie',
  ].any(title.contains);
}

/// Lehké / dietní jídlo (podle štítku).
bool _light(Recipe r) =>
    _hasAny(r.category, ['dietn']) ||
    r.tags.any((t) => _hasAny(t, ['dietn', 'lehk', 'fit', 'nízkokalor']));

/// Jak dlouho se uvařené jídlo znovu nedoporučuje.
const _repeatDays = 10;

/// Kolik dní uplynulo od posledního vaření (kalendářně), nebo `null`.
int? daysSinceCooked(Recipe r, DateTime now) {
  final at = r.lastCookedAt?.toLocal();
  if (at == null) return null;
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
  return days < 0 ? 0 : days;
}

/// Naposledy vařené recepty (nejnovější první), nejvýš [days] dní zpátky.
List<Recipe> recentlyCooked(
  List<Recipe> recipes,
  DateTime now, {
  int days = _repeatDays,
}) => [
  for (final r in recipes)
    if (!r.isDeleted && (daysSinceCooked(r, now) ?? days + 1) <= days) r,
]..sort((a, b) => b.lastCookedAt!.compareTo(a.lastCookedAt!));

String _when(int days) => switch (days) {
  0 => 'dnes',
  1 => 'včera',
  2 => 'předevčírem',
  _ => 'před $days dny',
};

/// Připomenutí, co se nedávno vařilo – jen když je to pár dní.
String? hinkulinMemoryLine(List<Recipe> recipes, DateTime now) {
  final last = recentlyCooked(recipes, now, days: 4).firstOrNull;
  if (last == null) return null;
  final days = daysSinceCooked(last, now)!;
  final when = _when(days);
  return '${when[0].toUpperCase()}${when.substring(1)} bylo na stole: '
      '${last.title}. Příště navrhnu něco jiného.';
}

/// Nedávno vařená jídla pro AI, aby je nenavrhovala znovu.
String hinkulinRecentContext(List<Recipe> recipes, DateTime now) {
  final recent = recentlyCooked(recipes, now).take(6).toList();
  if (recent.isEmpty) return '';
  final list = [
    for (final r in recent) '${r.title} (${_when(daysSinceCooked(r, now)!)})',
  ].join(', ');
  return 'Nedávno se vařilo: $list. Když vymýšlíš, co uvařit, navrhni něco '
      'jiného, pokud si o to uživatel sám neřekne.';
}

/// Akce na hlavní surovinu jídla.
PriceOffer? mainOffer(DishOnSale deal) => deal.onSale[deal.mainGroup];

String _money(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} Kč';

/// Proč se jídlo vyplatí: „V akci: Kuřecí prsa 119,90 Kč, Tesco, do 24. 12.“.
String? dealLine(DishOnSale deal) {
  final o = mainOffer(deal);
  if (o == null) return null;
  final shop = chainById(o.chain)?.name ?? o.chain;
  return 'V akci: ${o.product}${o.label.isNotEmpty ? ' (${o.label})' : ''} '
      '${_money(o.price)}, $shop${o.needsLoyalty ? ' s kartou' : ''}'
      ', do ${o.validTo.day}. ${o.validTo.month}.';
}

/// Několik jídel z kuchařky, na která je teď něco v akci. Nedávno vařená
/// jsou až na konci a stejná hlavní surovina se neopakuje, dokud je z čeho
/// vybírat.
List<Recipe> dealRecipes(
  List<Recipe> recipes,
  Map<String, DishOnSale> deals,
  DateTime now, {
  int limit = 3,
}) {
  final found = [
    for (final r in recipes)
      if (!r.isDeleted && deals.containsKey(r.id)) r,
  ];
  bool recent(Recipe r) =>
      (daysSinceCooked(r, now) ?? _repeatDays) < _repeatDays;
  found.sort((a, b) {
    if (recent(a) != recent(b)) return recent(a) ? 1 : -1;
    final byDeal = compareDishes(deals[a.id]!, deals[b.id]!);
    return byDeal != 0 ? byDeal : a.id.compareTo(b.id);
  });
  final groups = <String>{};
  final varied = [
    for (final r in found)
      if (groups.add(deals[r.id]!.mainGroup)) r,
  ];
  return [
    ...varied,
    for (final r in found)
      if (!varied.contains(r)) r,
  ].take(limit).toList();
}

/// Doporučí jeden recept podle části dne. Výběr je stálý po celou část
/// dne, takže doporučení „neposkakuje“ při každém překreslení. Ze dne na den
/// se vhodné recepty střídají, než se zopakují. Co se nedávno vařilo, se
/// vynechá, a dva dny ze tří má přednost jídlo z akce ([deals]).
Recipe? recommendFor(
  List<Recipe> recipes,
  DateTime now, {
  Map<String, DishOnSale> deals = const {},
}) {
  final usable = [
    for (final r in recipes)
      if (!r.isDeleted) r,
  ];
  if (usable.isEmpty) return null;
  final slot = daySlotOf(now);
  // Celý čas včetně odležení; recept bez času se nevyřazuje (jen v noci).
  bool within(Recipe r, int limit) => r.effectiveTotalMinutes <= limit;
  bool quick(Recipe r, int limit) =>
      r.effectiveTotalMinutes > 0 && within(r, limit);
  final seed = now.year * 10000 + now.month * 100 + now.day;
  final breakfasts = [
    for (final r in usable)
      if (_breakfast(r)) r,
  ];
  // Obden (lichý den) se k obědu a večeři dává přednost lehkým jídlům.
  final lightDay = seed.isOdd;
  final preferred = [
    for (final r in usable)
      if (switch (slot) {
        DaySlot.rano =>
          breakfasts.isEmpty ? _sweet(r) && !_main(r) : _breakfast(r),
        DaySlot.dopoledne => _main(r) && within(r, 180),
        DaySlot.poledne => _main(r) && within(r, 90),
        DaySlot.odpoledne => _sweet(r),
        DaySlot.vecer => _main(r) && within(r, 60),
        DaySlot.noc => _snacks.contains(groupOf(r).id) && quick(r, 20),
      })
        r,
  ];
  final light = [
    for (final r in preferred)
      if (_light(r)) r,
  ];
  final meal =
      slot == DaySlot.poledne ||
      slot == DaySlot.dopoledne ||
      slot == DaySlot.vecer;
  final dishes = [
    for (final r in usable)
      if (!_extra(r)) r,
  ];
  final pool = meal && lightDay && light.isNotEmpty
      ? light
      : preferred.isNotEmpty
      ? preferred
      : dishes.isNotEmpty
      ? dishes
      : usable;
  final day =
      DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  final recent = recentlyCooked(usable, now);
  // Po včerejším kuřeti raději ne zase kuře (platí pro oběd a večeři).
  final lastGroups = {
    if (meal)
      for (final r in recent)
        if (daysSinceCooked(r, now)! <= 2) groupOf(r).id,
  };
  var choice = pool;
  void prefer(bool Function(Recipe) test) {
    final better = [
      for (final r in choice)
        if (test(r)) r,
    ];
    if (better.isNotEmpty) choice = better;
  }

  prefer((r) => !recent.contains(r));
  if (lastGroups.isNotEmpty) {
    prefer((r) => !lastGroups.contains(groupOf(r).id));
  }
  if (meal && deals.isNotEmpty && day % 3 != 0) {
    prefer((r) => deals.containsKey(r.id));
  }
  // Pořadí je zamíchané, ale stálé; každý den se posune o jedno místo.
  final order = [...choice]
    ..sort((a, b) => a.id.compareTo(b.id))
    ..shuffle(Random(slot.index));
  return order[day % order.length];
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
/// Pravidla pro AI. [name] je nastavená přezdívka nebo jméno (prázdné =
/// neoslovovat jménem); [introduced] říká, že se už jednou představil.
String hinkulinRules({required String name, required bool introduced}) {
  final who = name.trim();
  return [
    'Odpovídej jako Hinkulín, veselá česká vařečka s kuchařskou čepicí: '
        'tykej, buď stručný (nejvýš 4 věty), vtipný, ale věcně přesný.',
    introduced
        ? 'Uživatel tě zná: nezdrav ho a nepředstavuj se, odpovídej rovnou '
              'k věci.'
        : 'Je to váš první rozhovor: v první odpovědi jednou krátce pozdrav '
              'a představ se, v dalších odpovědích už nikdy.',
    who.isEmpty
        ? 'Uživatele neoslovuj jménem ani přezdívkou.'
        : 'Uživatel chce, abys ho oslovoval „$who“ (přesně takhle, jiné '
              'jméno nepoužívej); oslov ho jen občas, ne v každé odpovědi.',
    'Neměň nastavené časy ani teploty, nepotvrzuj, že je jídlo hotové nebo '
        'propečené, a recept nepřepisuj – když navrhuješ úpravu, vrať ji jako '
        'návrh, který si uživatel sám potvrdí.',
  ].join(' ');
}

/// Krátké připomenutí ke každé další zprávě v rozhovoru.
const hinkulinFollowUp =
    'Pokračuj v rozhovoru: nezdrav, nepředstavuj se, odpověz rovnou.';

/// Odstraní úvodní „Ahoj, tady Hinkulín!“, když už se představil.
String stripHinkulinIntro(String reply) {
  final cleaned = reply.replaceFirst(
    RegExp(
      r'^\s*(ahoj|čau|nazdar|zdravím|dobrý den)[^.!?\n]*?(tady|jsem)\s+'
      r'hinkulín[^.!?\n]*[.!?]+\s*',
      caseSensitive: false,
    ),
    '',
  );
  return cleaned.trim().isEmpty ? reply : cleaned;
}

/// Slova, která v otázce nic neříkají o jídle.
const _stopWords = {
  'chci',
  'chtel',
  'chtela',
  'bych',
  'neco',
  'nejake',
  'nejaky',
  'nejakou',
  'jak',
  'jaky',
  'jakou',
  'kde',
  'mam',
  'mas',
  'muzu',
  'dnes',
  'dneska',
  'zitra',
  'uvarit',
  'varit',
  'udelat',
  'recept',
  'recepty',
  'receptu',
  'prosim',
  'nebo',
  'ktery',
  'ktere',
  'kterou',
  'pro',
  'bez',
  'pod',
  'nad',
  'tak',
  'taky',
  'jen',
  'jidlo',
  'jidla',
  'dobre',
  'dobreho',
};

/// Hledání v kuchařce bez AI. Recept musí obsahovat všechna slova z otázky
/// (stačí začátek slova, takže „kuřecím“ najde „kuřecí“); když žádný
/// nevyhoví, nabídnou se jen recepty, které mají aspoň jedno slovo v názvu.
/// Shody v názvu mají přednost před shodami v surovinách.
List<Recipe> hinkulinFindRecipes(
  List<Recipe> recipes,
  String text, {
  int limit = 3,
}) {
  final words = {
    for (final w in foldText(text).split(RegExp(r'[^a-z0-9]+')))
      if (w.length >= 3 && !_stopWords.contains(w))
        w.substring(0, min(w.length, 5)),
  };
  if (words.isEmpty) return const [];
  final full = <(Recipe, int)>[];
  final partial = <(Recipe, int)>[];
  for (final r in recipes) {
    if (r.isDeleted) continue;
    final title = foldText(r.title);
    final rest = foldText(
      [r.category, ...r.tags, for (final i in r.ingredients) i.name].join(' '),
    );
    var inTitle = 0;
    var anywhere = 0;
    for (final w in words) {
      if (title.contains(w)) {
        inTitle++;
        anywhere++;
      } else if (rest.contains(w)) {
        anywhere++;
      }
    }
    if (anywhere == words.length) {
      full.add((r, inTitle));
    } else if (inTitle > 0) {
      partial.add((r, inTitle));
    }
  }
  final pick = full.isNotEmpty ? full : partial;
  pick.sort((a, b) {
    final byTitle = b.$2.compareTo(a.$2);
    return byTitle != 0 ? byTitle : a.$1.title.compareTo(b.$1.title);
  });
  return [for (final (r, _) in pick.take(limit)) r];
}

/// Ptá se uživatel na akce / slevy / letáky?
bool asksAboutSales(String text) =>
    RegExp(r'slev|akc[ie]|akcni|letak|vyprodej|zlevn').hasMatch(foldText(text));

/// Aktuální akce pro AI: jen platné dnes nebo zítra, nejvýhodnější první.
/// AI dostane skutečné ceny, aby si žádné nevymýšlela.
String hinkulinSalesContext(
  List<PriceOffer> offers,
  DateTime now, {
  int limit = 40,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = today.add(const Duration(days: 1));
  final valid = [
    for (final o in offers)
      if (o.verified &&
          !o.isRegular &&
          (o.activeOn(today) || o.activeOn(tomorrow)))
        o,
  ]..sort((a, b) => (b.discountPercent ?? 0).compareTo(a.discountPercent ?? 0));
  if (valid.isEmpty) {
    return 'Aktuální akce teď v aplikaci nejsou načtené. Ceny ani akce si '
        'nevymýšlej; řekni, ať se uživatel podívá do „Jídla z akcí“.';
  }
  String money(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} Kč';
  final lines = [
    for (final o in valid.take(limit))
      '- ${o.product}${o.label.isNotEmpty ? ' (${o.label})' : ''}: '
          '${money(o.price)}, ${chainById(o.chain)?.name ?? o.chain}'
          '${o.needsLoyalty ? ' s kartou ${o.loyalty}'.trimRight() : ''}'
          ', platí do ${o.validTo.day}. ${o.validTo.month}.',
  ];
  return [
    'Aktuální ověřené akce v obchodech v Sušici (z letáků v aplikaci):',
    ...lines,
    'Navrhuj jídla jen z těchto akcí a běžných základních surovin. U surovin '
        'z akce uveď obchod a cenu. Jiné ceny ani akce si nevymýšlej. Ideálně '
        'vše z jednoho obchodu.',
  ].join('\n');
}
