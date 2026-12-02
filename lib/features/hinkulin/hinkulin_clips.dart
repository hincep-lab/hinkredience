// Katalog animací Hinkulína (z app/manifest.json dodaného balíčku).
// Animace jsou průhledné animované WebP 450 × 450, 24 snímků/s,
// kotva (225, 399) – konec rukojeti.
//
// Export z vektorového zdroje balíčku (zdroj/export-webp.cjs) s nastavením
// SIZE=450 FPS=24 Q=70 M=6 (libwebp, ztrátové s průhledností). Kompromis:
// ostré i ve 164 dp v chatu, plynulé, a celkem jen asi o 4 MB víc než
// původních 300 px / 30 fps. Jedno rozlišení pro všechny obrazovky.

enum HinkulinClipCategory { basic, cooking, humor }

/// Jak se animace do telefonu dostane. Zatím jsou všechny přibalené
/// v aplikaci; [remote] je připravené pro budoucí stahování podle potřeby.
enum HinkulinClipDelivery { bundled, remote }

class HinkulinClip {
  const HinkulinClip(
    this.id,
    this.name,
    this.category,
    this.duration,
    this.loop,
    this.use, {
    this.delivery = HinkulinClipDelivery.bundled,
  });
  final String id;
  final String name;
  final HinkulinClipCategory category;

  /// Délka v sekundách.
  final double duration;
  final bool loop;

  /// K čemu je určená.
  final String use;

  /// Přibalená, nebo stahovaná podle potřeby (zatím vše přibalené).
  final HinkulinClipDelivery delivery;

  String get asset => 'assets/hinkulin/anim/$id.webp';
}

/// Statický portrét pro omezený pohyb a vypnutou animaci.
const hinkulinStill = 'assets/hinkulin/hinkulin.webp';

const hinkulinClips = <HinkulinClip>[
  HinkulinClip(
    'idle',
    'Klidový stav',
    HinkulinClipCategory.basic,
    8.0,
    true,
    'Výchozí stav, čtení receptu',
  ),
  HinkulinClip(
    'greeting',
    'Přivítání',
    HinkulinClipCategory.basic,
    2.45,
    false,
    'První otevření aplikace',
  ),
  HinkulinClip(
    'thumb_up',
    'Palec nahoru',
    HinkulinClipCategory.basic,
    1.8,
    false,
    'Uložení, odškrtnutí položky',
  ),
  HinkulinClip(
    'thinking',
    'Přemýšlení',
    HinkulinClipCategory.basic,
    2.8,
    false,
    'Vyhledávání a krátká prodleva',
  ),
  HinkulinClip(
    'point_left',
    'Ukazování doleva',
    HinkulinClipCategory.basic,
    1.9,
    false,
    'Předchozí krok',
  ),
  HinkulinClip(
    'point_right',
    'Ukazování doprava',
    HinkulinClipCategory.basic,
    1.9,
    false,
    'Další krok',
  ),
  HinkulinClip(
    'point_up',
    'Ukazování nahoru',
    HinkulinClipCategory.basic,
    1.9,
    false,
    'Ovládací prvek nad maskotem',
  ),
  HinkulinClip(
    'point_down',
    'Ukazování dolů',
    HinkulinClipCategory.basic,
    1.9,
    false,
    'Ovládací prvek pod maskotem',
  ),
  HinkulinClip(
    'surprise',
    'Překvapení',
    HinkulinClipCategory.basic,
    1.75,
    false,
    'Nečekané oznámení',
  ),
  HinkulinClip(
    'excited',
    'Nadšení',
    HinkulinClipCategory.basic,
    2.15,
    false,
    'Přidání do oblíbených, zahájení vaření',
  ),
  HinkulinClip(
    'celebrate',
    'Oslava dokončeného receptu',
    HinkulinClipCategory.basic,
    2.9,
    false,
    'Dokončení receptu',
  ),
  HinkulinClip(
    'waiting',
    'Čekání a netrpělivost',
    HinkulinClipCategory.basic,
    4.4,
    true,
    'Delší čekání na odpověď',
  ),
  HinkulinClip(
    'timer',
    'Minutka při vaření',
    HinkulinClipCategory.basic,
    4.8,
    true,
    'Ikona běžící minutky',
  ),
  HinkulinClip(
    'timer_done',
    'Upozornění na dokončení časovače',
    HinkulinClipCategory.basic,
    2.3,
    false,
    'Doběhnutí minutky',
  ),
  HinkulinClip(
    'sad',
    'Smutek při neúspěšné akci',
    HinkulinClipCategory.basic,
    2.5,
    false,
    'Nevydařená akce',
  ),
  HinkulinClip(
    'sorry',
    'Omluva při chybě aplikace',
    HinkulinClipCategory.basic,
    2.8,
    false,
    'Zobrazení chyby aplikace',
  ),
  HinkulinClip(
    'laugh',
    'Smích',
    HinkulinClipCategory.basic,
    2.45,
    false,
    'Odlehčená pozitivní reakce',
  ),
  HinkulinClip(
    'wink',
    'Mrknutí na uživatele',
    HinkulinClipCategory.basic,
    1.55,
    false,
    'Drobná odměna nebo pozdrav',
  ),
  HinkulinClip(
    'goodbye',
    'Rozloučení',
    HinkulinClipCategory.basic,
    2.7,
    false,
    'Zavření režimu vaření',
  ),
  HinkulinClip(
    'sleep',
    'Spánek',
    HinkulinClipCategory.basic,
    5.4,
    true,
    'Dlouhá nečinnost',
  ),
  HinkulinClip(
    'stir',
    'Míchání omáčky v hrnci',
    HinkulinClipCategory.cooking,
    3.3,
    true,
    'Krok míchání omáčky',
  ),
  HinkulinClip(
    'taste',
    'Ochutnávání jídla',
    HinkulinClipCategory.cooking,
    2.7,
    false,
    'Kontrola chuti omáčky',
  ),
  HinkulinClip(
    'chop',
    'Krájení zeleniny',
    HinkulinClipCategory.cooking,
    3.75,
    false,
    'Krok krájení zeleniny',
  ),
  HinkulinClip(
    'salt',
    'Solení jídla',
    HinkulinClipCategory.cooking,
    2.6,
    false,
    'Dochucení solí',
  ),
  HinkulinClip(
    'pepper',
    'Mletí pepře',
    HinkulinClipCategory.cooking,
    2.7,
    false,
    'Dochucení pepřem',
  ),
  HinkulinClip(
    'dough',
    'Příprava těsta',
    HinkulinClipCategory.cooking,
    3.6,
    true,
    'Krok míchání těsta',
  ),
  HinkulinClip(
    'grill',
    'Grilování',
    HinkulinClipCategory.cooking,
    3.2,
    true,
    'Krok grilování',
  ),
  HinkulinClip(
    'oven',
    'Kontrola jídla v troubě',
    HinkulinClipCategory.cooking,
    3.45,
    false,
    'Kontrola pečení',
  ),
  HinkulinClip(
    'cookbook',
    'Listování kuchařkou',
    HinkulinClipCategory.cooking,
    3.1,
    false,
    'Otevření kuchařky nebo sbírky',
  ),
  HinkulinClip(
    'idea',
    'Přemýšlení nad novým receptem',
    HinkulinClipCategory.cooking,
    3.4,
    false,
    'Prázdný editor nového receptu',
  ),
  HinkulinClip(
    'delicious',
    'Pochvala výborného jídla',
    HinkulinClipCategory.cooking,
    2.7,
    false,
    'Hodnocení pokrmu',
  ),
  HinkulinClip(
    'serve',
    'Servírování hotového pokrmu',
    HinkulinClipCategory.cooking,
    2.8,
    false,
    'Závěr receptu nebo zobrazení výsledku',
  ),
  HinkulinClip(
    'pepper_sneeze',
    'Uprchlá pepřenka a kýchnutí',
    HinkulinClipCategory.humor,
    3.45,
    false,
    'Vzácně při práci s kořením',
  ),
  HinkulinClip(
    'hot_sauce',
    'Příliš horká omáčka',
    HinkulinClipCategory.humor,
    3.6,
    false,
    'Vzácně při ochutnávání',
  ),
  HinkulinClip(
    'hat_over_eyes',
    'Čepice přes oči',
    HinkulinClipCategory.humor,
    3.35,
    false,
    'Krátká reakce po delším čekání',
  ),
  HinkulinClip(
    'flour_cloud',
    'Mouka úplně všude',
    HinkulinClipCategory.humor,
    3.7,
    false,
    'Vzácně při přípravě těsta',
  ),
  HinkulinClip(
    'sneak_taste',
    'Nenápadné ochutnávání',
    HinkulinClipCategory.humor,
    3.5,
    false,
    'Vzácně po otevření receptu',
  ),
  HinkulinClip(
    'doze_startle',
    'Usne a lekne se',
    HinkulinClipCategory.humor,
    4.55,
    false,
    'Po delším čekání mimo časovač',
  ),
  HinkulinClip(
    'burnt_toast',
    'Připálená topinka',
    HinkulinClipCategory.humor,
    3.85,
    false,
    'Vzácně u pečení',
  ),
  HinkulinClip(
    'pancake_hat',
    'Palačinka skončí na čepici',
    HinkulinClipCategory.humor,
    4.05,
    false,
    'Vzácně při obracení palačinek',
  ),
  HinkulinClip(
    'dropped_tool',
    'Upuštěné kuchyňské náčiní',
    HinkulinClipCategory.humor,
    3.35,
    false,
    'Krátký náhodný gag při vaření',
  ),
  HinkulinClip(
    'act_normal',
    'Jako by se nic nestalo',
    HinkulinClipCategory.humor,
    3.5,
    false,
    'Vzácně po nezdařeném kuchařském kroku',
  ),
  HinkulinClip(
    'runaway_tomato',
    'Rajče se kutálí z prkénka',
    HinkulinClipCategory.humor,
    3.4,
    false,
    'Vzácně při krájení zeleniny',
  ),
  HinkulinClip(
    'butter_escape',
    'Kluzká kostka másla',
    HinkulinClipCategory.humor,
    3.15,
    false,
    'Vzácně při přípravě těsta',
  ),
];

final hinkulinClipById = {for (final c in hinkulinClips) c.id: c};

/// Doporučené vazby na události aplikace (z manifestu).
const hinkulinEventClips = <String, String>{
  'app_open': 'greeting',
  'recipe_open': 'cookbook',
  'search': 'thinking',
  'recipe_saved': 'thumb_up',
  'favorite_added': 'excited',
  'shopping_list_created': 'thumb_up',
  'shopping_item_checked': 'thumb_up',
  'cooking_started': 'excited',
  'recipe_step_next': 'point_right',
  'recipe_step_previous': 'point_left',
  'timer_started': 'timer',
  'timer_finished': 'timer_done',
  'timer_cancelled': 'idle',
  'recipe_completed': 'celebrate',
  'app_error': 'sorry',
  'inactivity': 'waiting',
  'prolonged_inactivity': 'sleep',
  'user_active': 'idle',
  'cooking_closed': 'goodbye',
};
