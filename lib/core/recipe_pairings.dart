import '../data/recipe.dart';
import 'kitchen_math.dart' show foldText;

enum PairingKind { side, dip }

class RecipePairing {
  const RecipePairing({
    required this.kind,
    required this.title,
    required this.reason,
    this.recipeId,
  });

  final PairingKind kind;
  final String title;
  final String reason;
  final String? recipeId;
}

typedef _Choice = (PairingKind, String, String, List<String>);

const _fries = (
  PairingKind.side,
  'Domácí hranolky',
  'Křupavá příloha, která snese i dip.',
  ['domaci hranolk', 'bramborove hranolk', 'hranolk'],
);
const _wedges = (
  PairingKind.side,
  'Pečené brambory',
  'Opečené brambory doplní maso bez těžké omáčky.',
  ['pecene brambor', 'bramborove mesick'],
);
const _mash = (
  PairingKind.side,
  'Bramborová kaše',
  'Jemná kaše dobře nabere šťávu nebo omáčku.',
  ['bramborova kase', 'bramborove pyre'],
);
const _rice = (
  PairingKind.side,
  'Dušená rýže',
  'Neutrální příloha dobře nasaje omáčku.',
  ['dusena ryze', 'ryze jako priloha', 'varena ryze', 'ryze v k70', 'ryze'],
);
const _pasta = (
  PairingKind.side,
  'Těstoviny',
  'Krátké těstoviny zachytí omáčku.',
  [
    'testoviny jako priloha',
    'varene testoviny',
    'domaci testoviny',
    'testoviny',
  ],
);
const _dumplings = (
  PairingKind.side,
  'Houskový knedlík',
  'Nasaje omáčku, aniž by přebil její chuť.',
  ['houskovy knedlik', 'houskove knedlik', 'houskovych knedlik'],
);
const _salad = (
  PairingKind.side,
  'Okurkový salát',
  'Studený sladkokyselý salát osvěží smažené nebo pečené jídlo.',
  ['okurkovy salat'],
);
const _bread = (
  PairingKind.side,
  'Čerstvý chléb',
  'K omáčce a na vytření talíře.',
  ['domaci chleb', 'kvaskovy chleb', 'chleb'],
);
const _belgian = (
  PairingKind.dip,
  'Belgická omáčka',
  'Sladkokyselá a krémová ke smaženému.',
  ['belgicka omacka'],
);
const _cheddar = (
  PairingKind.dip,
  'Čedarový dip',
  'Sýrový dip na namáčení křupavých kousků.',
  ['cedarovy dip'],
);
const _tasty = (
  PairingKind.dip,
  'Burgerová omáčka ve stylu Big Tasty',
  'Lehce kouřová chuť do bulky.',
  ['big tasty'],
);
const _mac = (
  PairingKind.dip,
  'Burgerová omáčka ve stylu Big Macu',
  'Kyselá okurka vyváží šťavnaté maso a sýr.',
  ['big mac'],
);
const _dill = (
  PairingKind.dip,
  'Pažitkový dip s koprem',
  'Svěží bylinky nepřehluší jemnou rybu.',
  ['pazitkovy dip s koprem'],
);
const _mustard = (
  PairingKind.dip,
  'Medovo-hořčičný dip',
  'Sladká hořčice sedí k opečenému kuřeti.',
  ['medovo-horcicny dip', 'medovo horcicny dip'],
);
const _apple = (
  PairingKind.dip,
  'Jablečno-křenový dip',
  'Lehká kyselost a křen se hodí k vepřovému.',
  ['jablecno-krenovy dip', 'jablecno krenovy dip'],
);
const _bbq = (
  PairingKind.dip,
  'Uzený BBQ dip',
  'Kouřová chuť zvýrazní grilované nebo pečené maso.',
  ['uzeny bbq dip'],
);
const _pepper = (
  PairingKind.dip,
  'Dip z pečené papriky a fety',
  'Slaná feta a sladká paprika oživí jemné kuře nebo zeleninu.',
  ['dip z pecene papriky a fety'],
);

const _veka = (
  PairingKind.side,
  'Veka nebo rohlík',
  'Klasické pečivo k pomazánce nebo lahůdkovému salátu.',
  ['veka', 'domaci veka', 'maslove rohliky'],
);
const _boiled = (
  PairingKind.side,
  'Vařené brambory',
  'Jednoduchá příloha, která nechá vyniknout hlavní jídlo.',
  ['varene brambor', 'vareny brambor'],
);
const _greens = (
  PairingKind.side,
  'Zelené fazolky',
  'Lehká zelenina k masu nebo rybě.',
  ['zelene fazolk', 'fazolky na masle'],
);
const _veg = (
  PairingKind.side,
  'Čerstvá zelenina',
  'Křupavá zelenina odlehčí pečené nebo smažené jídlo.',
  ['talir cerstve zeleniny', 'cerstva zelenina'],
);
const _couscous = (
  PairingKind.side,
  'Kuskus',
  'Rychlá příloha, která nasaje šťávu z masa a koření.',
  ['kuskus jako priloha', 'vareny kuskus', 'kuskus'],
);
const _slaw = (
  PairingKind.side,
  'Zelný salát',
  'Křupavá kyselá příloha k vepřovému a trhanému masu.',
  ['zelny salat', 'coleslaw'],
);
const _bun = (
  PairingKind.side,
  'Burgerová bulka',
  'Vejde se do ní i zelný salát a trocha omáčky.',
  ['burgerova bulka', 'burgerove bulky', 'domaci bulky'],
);
const _pita = (
  PairingKind.side,
  'Pita',
  'Placka k masu, zelenině a dipu.',
  ['pita', 'pita chleb', 'pita placky'],
);
const _naan = (
  PairingKind.side,
  'Naan',
  'Placka na nabírání krémové omáčky.',
  ['naan', 'placka naan'],
);
const _fruit = (
  PairingKind.side,
  'Čerstvé ovoce',
  'Ovoce přidá šťavnatost, aniž by bylo potřeba víc cukru.',
  ['cerstve ovoce', 'ovocny salat'],
);
const _garlic = (
  PairingKind.dip,
  'Česnekový dip k pizze',
  'Na namáčení okrajů pizzy nebo k pečeným bramborám.',
  ['cesnekovy dip k pizze'],
);
const _herbs = (
  PairingKind.dip,
  'Parmazánový dip s bylinkami',
  'Bylinková chuť sedí k zelenině, bramborám a toastům.',
  ['parmazanovy dip s bylinkami'],
);
const _tartar = (
  PairingKind.dip,
  'Domácí tatarka',
  'Kyselá okurka vyváží smažené jídlo.',
  ['domaci tatark', 'tatark', 'tatarska omack'],
);
const _yogurt = (
  PairingKind.dip,
  'Bílý jogurt',
  'Malá lžíce jemného jogurtu ke sladkému jídlu.',
  ['bily jogurt'],
);

bool _mentions(String text, List<String> words) => words.any(text.contains);

// Konkrétní jídla mají přednost před obecnou kategorií (např. bramborový
// a fazolový guláš nepotřebují knedlík jako klasický masový guláš).
List<_Choice> _choices(String title, String category) {
  bool has(List<String> terms) => _mentions(title, terms);
  bool inCat(List<String> terms) => _mentions(category, terms);

  if (inCat(['dipy', 'marinady']) ||
      has(['pizza testo', 'predtesto']) ||
      title == 'biga') {
    return const [];
  }
  if (has(['drstk', 'bramborack', 'zelnack', 'gulasov', 'cockova polevk'])) {
    return const [_bread];
  }
  if (inCat(['polevk']) ||
      (!inCat(['omack']) && has(['polevk', 'vyvar', 'kulajd', 'pho bo']))) {
    return const [];
  }
  if (has(['vafl', 'palacink', 'livanc', 'mlecna ryze', 'ovesna kase'])) {
    return const [_fruit, _yogurt];
  }
  if (inCat(['dezert', 'sladk', 'moucnik', 'cukrov']) ||
      has([
        'rohlicky',
        'linecke',
        'babovk',
        'vanilkovy dort',
        'tiramisu',
        'muffin',
      ])) {
    return const [];
  }
  if (inCat(['lahud']) || has(['pomazank', 'sunkova pena'])) {
    return const [_veka];
  }
  if (has(['sunkov', 'syrov']) && has(['toast', 'toust'])) {
    return const [_veg, _mac];
  }
  if (has(['omelet', 'michana vajicka'])) return const [_bread, _veg];
  if (inCat(['snidan'])) return const [];
  if (has(['nuget', 'nugget', 'strips'])) {
    return const [_fries, _salad, _belgian, _cheddar];
  }
  if (has(['smazeny syr', 'smazak', 'smazene zampiony'])) {
    return const [_boiled, _salad, _tartar];
  }
  if (has(['pizza'])) return const [_garlic];
  if (has(['bramborovy gulas', 'fazolovy gulas'])) return const [_bread];
  if (has([
    'burger',
    'trhane kure',
    'trhan',
    'pulled pork',
    'pulled chicken',
  ])) {
    return const [_bun, _slaw, _tasty];
  }
  if (has(['carnitas'])) return const [_rice, _pepper];
  if (has([
    'vepro knedlo',
    'moravsky vrabec',
    'znojemsk',
    'koprov',
    'rajsk',
    'svickov',
    'segedin',
    'plnene paprik',
  ])) {
    return const [_dumplings];
  }
  if (has(['gulas'])) return const [_dumplings, _bread];
  if (has(['bolonska omacka', 'parmigiana'])) return const [_pasta, _salad];
  if (has(['paprice', 'stroganov', 'stroganoff'])) return const [_rice, _pasta];
  if (has([
    'korma',
    'butter chicken',
    'tikka',
    'kari',
    'curry',
    'katsu kare',
  ])) {
    return const [_rice, _naan];
  }
  if (has([
    'kung pao',
    'kureci cina',
    'char siu',
    'bulgogi',
    'asijsky',
    'baskicke',
    'po spanelsku',
    'na cibuli',
  ])) {
    return const [_rice];
  }
  if (has(['recky salat'])) return const [_pita];
  if (has(['souvlaki', 'shawarma'])) return const [_pita, _pepper];
  if (has(['tajine'])) return const [_couscous];
  if (has(['papriky plnene'])) return const [_rice];
  if (has(['svedske masove kulic'])) return const [_mash];
  if (has(['masove koule']) && has(['se spaget', 'v rajcatove omacce'])) {
    return const [_pasta];
  }
  if (has(['ragu']) && has(['kure', 'kruti'])) return const [_rice, _mash];
  if (has(['losos', 'pstruh', 'treska', 'rybi filet']) || inCat(['ryby'])) {
    return const [_boiled, _greens, _dill];
  }
  if (has([
    'na medu a horcici',
    'frikase',
    'cacciatore',
    'po burgundsku',
    'hovezi lick',
    'veprove dusene',
    'hovezi dusene',
    'kureci ragu',
    'na zampion',
    'na kmine',
    'klobasky v rajc',
  ])) {
    return const [_mash, _bread];
  }
  if (has([
    'smazeny veprovy rizek',
    'kureci rizek',
    'kureci rizky',
    'holandsky',
  ])) {
    return const [_mash, _salad, _belgian];
  }
  if (has([
    'zebr',
    'krkovic',
    'kotlet',
    'panenka',
    'pecena plec',
    'veprova kapsa',
    'veprovy rizek',
  ])) {
    return const [_wedges, _slaw, _apple];
  }
  if (has(['vypecky', 'peceny kralik'])) return const [_dumplings, _boiled];
  if (has(['sekan', 'karbanat', 'masove kulic', 'masove koul'])) {
    return const [_mash, _salad, _belgian];
  }
  if (has([
    'francouzske brambor',
    'bramborova musaka',
    'musaka',
    'shepherd',
    'zape',
    'halusk',
    'pierogi',
    'plnene knedlik',
    'pad thai',
    'rizoto',
    'gnocchi',
    'testovin',
    'spaget',
    'lasagn',
    'z jednoho hrnce',
  ])) {
    return const [];
  }
  if (has(['hranolky'])) return const [_cheddar, _belgian];
  if (has(['pecene brambor', 'bramborak', 'brambory se spenatem'])) {
    return const [_garlic, _herbs];
  }
  if (inCat(['priloh', 'pecivo'])) return const [];
  if (has(['spanelsky ptacek'])) return const [_rice];
  if (has(['katuv sleh'])) return const [_rice, _fries];
  if (has(['boruvk', 'muffin'])) return const [];
  if (has(['pecene kure']) && has(['silnou stavou', 'omackou'])) {
    return const [_wedges, _rice];
  }
  if (inCat(['omack'])) return const [_rice, _mash];
  if (inCat(['drubez']) || has(['kure', 'kruti', 'stehna'])) {
    return const [_wedges, _rice, _mustard];
  }
  if (inCat(['hovezi']) || has(['hovezi steak', 'teleci steak'])) {
    return const [_mash];
  }
  if (inCat(['veprove', 'mlete maso'])) return const [_boiled, _apple];
  return const [];
}

// Odlišujeme přílohu od složek jako kopr nebo rajčata, a vlastní omáčku
// od dipu podávaného bokem. Detekce běží offline i pro nové recepty.
final _sideFood = RegExp(
  r'\b(ryz\w*|basmati|brambor\w*|hranolk\w*|knedl[iy]\w*|kuskus\w*|'
  r'kasi|kase|pyre|testovin\w*|spaget\w*|gnocchi|nudl\w*|chleb\w*|'
  r'peciv\w*|bulk\w*|bulc\w*|pita|pitou|tortill\w*|naan|'
  r'coleslaw\w*|topink\w*|toust\w*|zeln\w* salat\w*|okurkov\w* salat\w*)\b',
);
final _breadFood = RegExp(
  r'\b(chleb\w*|peciv\w*|topink\w*|toust\w*|veka|veku|vece|rohlik\w*)\b',
);
final _dipFood = RegExp(
  r'\b(dip\w*|tzatziki|tatark\w*|tatarsk\w* omack\w*|'
  r'belgick\w* omack\w*|jogurtov\w* omack\w*|big (mac\w*|tasty)|'
  r'aioli|burgerov\w* omack\w*)\b',
);
final _noDip = RegExp(
  r'\b(bez (slan\w* )?dip\w*|dip\w* (neni potreb\w*|nepridavej)|'
  r'vlastni omack\w*)\b',
);
final _sweetMenu = RegExp(r'\b(ovoc\w*|boruvk\w*|jahod\w*|jablk\w*)\b');
final _yogurtFood = RegExp(r'\b(jogurt\w*|zakysan\w* smetan\w*)\b');

bool _alreadyHas(Recipe dish, PairingKind kind, List<_Choice> choices) {
  final title = foldText(dish.title);
  final description = foldText(dish.description);
  final text = '$title | $description';
  if (kind == PairingKind.dip) {
    return _dipFood.hasMatch(text) ||
        _noDip.hasMatch(text) ||
        (choices.contains(_yogurt) && _yogurtFood.hasMatch(text));
  }
  if (choices.contains(_fruit)) return _sweetMenu.hasMatch(description);
  if (choices.length == 1 &&
      (choices.contains(_bread) || choices.contains(_veka))) {
    if (_mentions(description, ['bez peciva', 'bez chleba'])) return false;
    return _breadFood.hasMatch(text);
  }
  // U jednoduchých brambor a rýžových/těstovinových jídel už je
  // škrobová příloha přímo součástí jídla.
  if (_mentions(title, ['papriky plnene'])) return false;
  return _sideFood.hasMatch(text);
}

bool _namedInDescription(_Choice choice, String description) {
  // Pouze skutečný odkaz, ne opakování už napsaného obecného tipu.
  // Krátké shody jako „rýže“ v popisu nestačí pro přisouzení nového odkazu.
  final inflected = switch (choice) {
    _belgian => r'belgick\w* omack',
    _dill => r'pazitkov\w* dip\w* s koprem|koprov\w* dip',
    _mustard => r'medovo[ -]horcicn\w* dip',
    _apple => r'jablecno[ -]krenov\w* dip',
    _herbs => r'parmazanov\w* dip\w* s bylinkami',
    _garlic => r'cesnekov\w* dip\w* k pizze',
    _cheddar => r'cedarov\w* dip',
    _salad => r'okurkov\w* salat',
    _slaw => r'zeln\w* salat|coleslaw',
    _wedges => r'pecen\w* brambor',
    _boiled => r'varen\w* brambor',
    _mash => r'bramborov\w* kas',
    _dumplings => r'houskov\w* knedl',
    _bbq => r'uzen\w* bbq dip',
    _pepper => r'dip\w* z pecen\w* paprik\w* a fety',
    _tartar => r'tatark|tatarsk\w* omack',
    _ => null,
  };
  return (inflected != null && RegExp(inflected).hasMatch(description)) ||
      choice.$4.where((alias) => alias.length >= 7).any(description.contains);
}

final _allChoices = <_Choice>[
  _fries,
  _wedges,
  _mash,
  _rice,
  _pasta,
  _dumplings,
  _salad,
  _bread,
  _veka,
  _boiled,
  _greens,
  _veg,
  _couscous,
  _slaw,
  _bun,
  _pita,
  _naan,
  _fruit,
  _belgian,
  _cheddar,
  _tasty,
  _mac,
  _dill,
  _mustard,
  _apple,
  _bbq,
  _pepper,
  _garlic,
  _herbs,
  _tartar,
  _yogurt,
];

bool _suitable(Recipe recipe, _Choice choice) {
  final category = foldText(recipe.category);
  final title = foldText(recipe.title).trim();
  if (choice.$1 == PairingKind.dip) {
    return category == 'dipy' && _mentions(title, choice.$4);
  }
  if (_mentions(title, [
    's kuretem',
    's masem',
    's lososem',
    's omackou',
    'plnene',
    'plneny',
    'zape',
  ])) {
    return false;
  }
  final matchingTitle = choice.$4.any(
    (word) => title == word || title.startsWith('$word '),
  );
  final explicitSide =
      _mentions(category, ['priloh', 'salat']) ||
      recipe.tags.any((t) => foldText(t) == 'priloha');
  final explicitBread =
      (choice == _bread || choice == _veka) && _mentions(category, ['pecivo']);
  final standaloneRiceOrPasta =
      (choice == _rice || choice == _pasta) &&
      choice.$4
          .take(choice.$4.length - 1)
          .any((word) => title == word || title.startsWith('$word '));
  return (matchingTitle &&
          (explicitSide ||
              explicitBread ||
              standaloneRiceOrPasta ||
              choice == _dumplings)) ||
      ((explicitSide || choice == _dumplings || choice == _salad) &&
          _mentions(title, choice.$4));
}

/// Nabídne ověřitelné odkazy z vlastní kuchařky; jinak jen tip bez odkazu.
List<RecipePairing> pairingsFor(Recipe dish, Iterable<Recipe> recipes) {
  if (dish.isDeleted) return const [];
  final catalog = recipes.where((r) => !r.isDeleted && r.id != dish.id);
  final choices = _choices(foldText(dish.title), foldText(dish.category));
  final description = foldText(dish.description);
  final namedTip = description.startsWith('hodi se k tomu:');
  final usedIds = <String>{};
  final result = <RecipePairing>[];
  for (final kind in PairingKind.values) {
    final existing = _alreadyHas(dish, kind, choices);
    final options = existing
        ? (namedTip
              ? _allChoices.where(
                  (c) => c.$1 == kind && _namedInDescription(c, description),
                )
              : const <_Choice>[])
        : choices.where((c) => c.$1 == kind);
    for (final choice in options) {
      final hits =
          catalog
              .where((r) => _suitable(r, choice) && !usedIds.contains(r.id))
              .toList()
            ..sort((a, b) {
              final preferred = (b.isFavorite ? 1 : 0).compareTo(
                a.isFavorite ? 1 : 0,
              );
              if (preferred != 0) return preferred;
              final title = foldText(a.title).compareTo(foldText(b.title));
              return title == 0 ? a.id.compareTo(b.id) : title;
            });
      final hit = hits.firstOrNull;
      if (existing && hit == null) continue;
      if (hit != null) usedIds.add(hit.id);
      result.add(
        RecipePairing(
          kind: kind,
          title: hit?.title ?? choice.$2,
          reason: existing ? 'Otevřít recept z popisu' : choice.$3,
          recipeId: hit?.id,
        ),
      );
    }
  }
  return result;
}
