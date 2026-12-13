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

bool _mentions(String text, List<String> words) => words.any(text.contains);

// Dipy se nehádají podle surovin hlavního jídla; kombinace jsou záměrné.
List<_Choice> _choices(String title, String category) {
  if (_mentions(category, [
    'dipy',
    'polevk',
    'moucnik',
    'dezert',
    'cukrov',
    'sladk',
    'lahud',
    'snidan',
  ])) {
    return const [];
  }
  if (_mentions(title, [
    'dip ',
    'polevk',
    'vyvar',
    'muffin',
    'babovk',
    'mlecna ryze',
    'rohlicky',
    'linecke',
    'buchta',
    'palacink',
    'livanc',
  ])) {
    return const [];
  }
  if (_mentions(title, [
    'nuget',
    'nugget',
    'strips',
    'smazeny syr',
    'smazak',
  ])) {
    return const [_fries, _salad, _belgian, _cheddar];
  }
  if (_mentions(title, [
    'burger',
    'trhane kure',
    'trhane veprove',
    'pulled pork',
    'pulled chicken',
  ])) {
    return const [_fries, _tasty, _mac];
  }
  if (_mentions(title, [
    'gulas',
    'svickov',
    'rajsk',
    'koprov',
    'vepro knedlo',
    'segedin',
    'znojemsk',
  ])) {
    return title.contains('gulas')
        ? const [_dumplings, _bread]
        : const [_dumplings];
  }
  if (_mentions(title, [
    'paprice',
    'korma',
    'tikka',
    'kari',
    'curry',
    'stroganov',
    'stroganoff',
  ])) {
    return const [_rice, _pasta];
  }
  if (_mentions(title, ['losos', 'pstruh', 'treska', 'rybi filet'])) {
    return const [_wedges, _salad, _dill];
  }
  if (_mentions(title, [
    'testovin',
    'spaget',
    'rizoto',
    's ryzi',
    's brambor',
    's hranolk',
  ])) {
    return const [];
  }
  if (_mentions(title, ['rizek', 'rizky', 'holandsky'])) {
    return const [_mash, _salad, _belgian];
  }
  if (_mentions(title, [
    'zebr',
    'krkovic',
    'kotlet',
    'pecena plec',
    'veprova panenka',
  ])) {
    return const [_wedges, _salad, _apple, _bbq];
  }
  if (_mentions(title, [
    'pecene kure',
    'kureci steh',
    'kureci prs',
    'kureci krid',
    'spanelske kure',
  ])) {
    return const [_wedges, _rice, _mustard, _pepper];
  }
  if (_mentions(title, ['kure', 'veprove', 'hovezi', 'masove kulic']) &&
      _mentions(title, ['omack', 'rag', 'dusene'])) {
    return const [_rice, _mash];
  }
  return const [];
}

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
  return matchingTitle ||
      ((explicitSide || choice == _dumplings || choice == _salad) &&
          _mentions(title, choice.$4));
}

/// Nabídne ověřitelné odkazy z vlastní kuchařky; jinak jen tip bez odkazu.
List<RecipePairing> pairingsFor(Recipe dish, Iterable<Recipe> recipes) {
  if (dish.isDeleted) return const [];
  final catalog = recipes.where((r) => !r.isDeleted && r.id != dish.id);
  final choices = _choices(foldText(dish.title), foldText(dish.category));
  final usedIds = <String>{};
  return [
    for (final choice in choices)
      () {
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
        if (hit != null) usedIds.add(hit.id);
        return RecipePairing(
          kind: choice.$1,
          title: hit?.title ?? choice.$2,
          reason: choice.$3,
          recipeId: hit?.id,
        );
      }(),
  ];
}
