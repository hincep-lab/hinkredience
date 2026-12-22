import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:hinkredience/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/best_buy.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/app_theme.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_clips.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_lines.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_logic.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_settings.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_settings_screen.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_voice.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Recipe recipe(
  String id,
  String title, {
  String category = '',
  int minutes = 0,
  List<RecipeStep> steps = const [],
}) => Recipe(
  id: id,
  title: title,
  category: category,
  totalMinutes: minutes,
  steps: steps,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  test('na otázku o akcích dostane AI skutečné platné akce', () {
    expect(asksAboutSales('co zitra uvařit z aktuálních slev'), isTrue);
    expect(asksAboutSales('Co je v letáku Lidlu?'), isTrue);
    expect(asksAboutSales('jak dlouho péct kuře'), isFalse);
    final now = DateTime(2026, 12, 4, 20);
    PriceOffer offer(
      String product,
      double price,
      DateTime to, {
      String kind = 'promo',
    }) => PriceOffer(
      id: product,
      chain: 'Lidl',
      product: product,
      price: price,
      regularPrice: price * 2,
      validTo: to,
      sourceUrl: 'https://example.cz',
      kind: kind,
      verified: true,
    );
    final context = hinkulinSalesContext([
      offer('Kuřecí prsa', 129.9, DateTime(2026, 12, 7)),
      offer('Staré máslo', 39.9, DateTime(2026, 12, 2)),
      offer('Mléko běžně', 24.9, DateTime(2026, 12, 7), kind: 'regular'),
    ], now);
    expect(context, contains('Kuřecí prsa: 129,90 Kč, Lidl, platí do 7. 12.'));
    expect(context, isNot(contains('Staré máslo')));
    expect(context, isNot(contains('Mléko běžně')));
    expect(context, contains('nevymýšlej'));
    expect(hinkulinSalesContext(const [], now), contains('nejsou načtené'));
  });

  test('Hinkulín se představí jen jednou a oslovuje přezdívkou', () {
    final first = hinkulinRules(name: 'Pájo', introduced: false);
    expect(first, contains('jednou krátce pozdrav'));
    expect(first, contains('„Pájo“'));
    final later = hinkulinRules(name: '', introduced: true);
    expect(later, contains('nepředstavuj'));
    expect(later, contains('neoslovuj jménem'));
    expect(
      stripHinkulinIntro('Ahoj, tady Hinkulín! Tři týdny jsou moc brzy.'),
      'Tři týdny jsou moc brzy.',
    );
    expect(stripHinkulinIntro('Ahoj Pájo, tady Hinkulín. Klidně.'), 'Klidně.');
    expect(stripHinkulinIntro('Ahoj, jen tak dál!'), 'Ahoj, jen tak dál!');
  });

  test('bez AI najde recepty v kuchařce podle slov z otázky', () {
    final all = [
      recipe('a', 'Špagety carbonara', category: 'Těstoviny'),
      recipe('b', 'Kuřecí kari', category: 'Drůbež a králík'),
      recipe('c', 'Svíčková na smetaně', category: 'Hovězí maso'),
      recipe('d', 'Těstovinový salát', category: 'Těstoviny'),
    ];
    expect(hinkulinFindRecipes(all, 'spagety').map((r) => r.id), ['a']);
    expect(
      hinkulinFindRecipes(all, 'chtěl bych něco s kuřecím').map((r) => r.id),
      ['b'],
    );
    expect(hinkulinFindRecipes(all, 'těstoviny').map((r) => r.id).toSet(), {
      'a',
      'd',
    });
    expect(hinkulinFindRecipes(all, 'co dnes uvařit?'), isEmpty);
    expect(hinkulinFindRecipes(all, 'pizza'), isEmpty);
    // Slovo jen uvnitř suroviny (šleh → šlehačka) nestačí, když druhé
    // slovo nikde není.
    expect(
      hinkulinFindRecipes([
        ...all,
        recipe('e', 'Jahodové tiramisu').copyWith(
          ingredients: const [Ingredient(id: 'i', name: 'Šlehačka 33 %')],
        ),
      ], 'katuv sleh'),
      isEmpty,
    );
  });

  group('hlášky', () {
    test('je jich aspoň 100 a žádná není prázdná ani duplicitní', () {
      final all = [for (final l in hinkulinLines.values) ...l];
      expect(all.length, greaterThanOrEqualTo(100));
      expect(all.every((l) => l.trim().isNotEmpty), isTrue);
      expect(all.toSet().length, all.length);
    });

    test('každá část dne a situace z kódu má hlášky', () {
      for (final slot in DaySlot.values) {
        expect(hinkulinLines[slot.name], isNotEmpty, reason: slot.name);
      }
      for (final key in [
        'recept',
        'vareni_start',
        'krok',
        'posledni_krok',
        'minutka',
        'minutka_konec',
        'neumi',
        'tip',
        'vtip',
        'dotek',
        'vanoce',
        'zima',
        'leto',
        'podzim',
      ]) {
        expect(hinkulinLines[key], isNotEmpty, reason: key);
      }
    });

    test('žádná hláška netvrdí, že je jídlo hotové nebo propečené', () {
      final all = [for (final l in hinkulinLines.values) ...l];
      for (final bad in [
        'je hotové',
        'je propečen',
        'je upečen',
        'je uvařen',
      ]) {
        expect(all.where((l) => l.toLowerCase().contains(bad)), isEmpty);
      }
    });

    test('výběr se hned neopakuje', () {
      final picker = HinkulinLinePicker(random: Random(1), memory: 5);
      final seen = <String>[];
      for (var i = 0; i < 5; i++) {
        seen.add(picker.pick('tip')!);
      }
      expect(seen.toSet().length, 5);
    });
  });

  group('animace', () {
    test('katalog má všech 44 animací a každá má soubor', () {
      expect(hinkulinClips.length, 44);
      expect(hinkulinClipById.length, 44);
      for (final c in hinkulinClips) {
        expect(File(c.asset).existsSync(), isTrue, reason: c.asset);
        expect(c.duration, greaterThan(0));
      }
      expect(File(hinkulinStill).existsSync(), isTrue);
      for (final id in hinkulinEventClips.values) {
        expect(hinkulinClipById[id], isNotNull, reason: id);
      }
    });

    test('každá událost i gag má existující animaci', () {
      final d = HinkulinDirector(random: Random(1));
      for (final e in HinkulinEvent.values) {
        expect(hinkulinClipById[d.clipFor(e)], isNotNull, reason: '$e');
      }
      for (final g in hinkulinGags) {
        expect(hinkulinClipById[g]?.category, HinkulinClipCategory.humor);
      }
      final r = Random(2);
      for (final step in ['Nakrájej rajčata', 'Vypracuj těsto z mouky', 'x']) {
        expect(hinkulinClipById[gagForStep(step, r)], isNotNull);
      }
    });

    test('v klidu smyčka, reakce se po dohrání vrátí do stavu', () {
      final d = HinkulinDirector();
      expect(d.clip, 'idle');
      expect(hinkulinClipById[d.clip]!.loop, isTrue);
      d.push(HinkulinEvent.greet);
      expect(d.clip, 'greeting');
      d.finished();
      expect(d.clip, 'idle');
      d.timerRunning = true;
      expect(d.clip, 'timer');
      d
        ..timerRunning = false
        ..waiting = true;
      expect(d.clip, 'waiting');
    });

    test('dozvonění minutky nepřebije ťuknutí, naopak ano', () {
      final d = HinkulinDirector();
      d.push(HinkulinEvent.timerRinging);
      expect(d.push(HinkulinEvent.tap), isFalse);
      expect(d.clip, 'timer_done');
      d.finished();
      d.push(HinkulinEvent.tap);
      expect(d.push(HinkulinEvent.timerRinging), isTrue);
      expect(d.clip, 'timer_done');
    });

    test('stejná reakce znovu spustí animaci od začátku', () {
      final d = HinkulinDirector();
      d.push(HinkulinEvent.stepNext);
      final take = d.take;
      d.push(HinkulinEvent.stepNext);
      expect(d.take, greaterThan(take));
    });

    test('krok podle textu: krájí, solí, míchá, peče', () {
      expect(clipForStep('Cibuli nakrájej nadrobno.'), 'chop');
      expect(clipForStep('Osol a opepři.'), 'pepper');
      expect(clipForStep('Podle chuti osol.'), 'salt');
      expect(clipForStep('Vypracuj hladké těsto.'), 'dough');
      expect(clipForStep('Dej do trouby na 180 °C.'), 'oven');
      expect(clipForStep('Za stálého míchání promíchej.'), 'stir');
      expect(clipForStep('Ochutnej a dochuť.'), 'taste');
      expect(clipForStep('Maso opeč na pánvi.'), isNull);
      final d = HinkulinDirector();
      expect(d.clipFor(HinkulinEvent.stepNext, step: 'Nakrájej'), 'chop');
      expect(d.clipFor(HinkulinEvent.stepNext, step: 'Opeč'), 'point_right');
    });
  });

  group('doporučení', () {
    final recipes = [
      recipe('a', 'Guláš', category: 'Hovězí maso', minutes: 120),
      recipe('b', 'Lívance', category: 'Sladká jídla a dezerty', minutes: 25),
      recipe('c', 'Kuře na paprice', category: 'Drůbež a králík', minutes: 50),
    ];

    test('k obědu hlavní jídlo, odpoledne sladké', () {
      final noon = recommendFor(recipes, DateTime(2026, 12, 2, 12))!;
      expect(noon.id, isNot('b'));
      final afternoon = recommendFor(recipes, DateTime(2026, 12, 2, 15))!;
      expect(afternoon.id, 'b');
    });

    test('večer jen jídla do hodiny', () {
      final evening = recommendFor(recipes, DateTime(2026, 12, 2, 19))!;
      expect(evening.id, 'c');
    });

    test('ráno snídaně, ne carbonara; obden lehké jídlo', () {
      final all = [
        ...recipes,
        recipe(
          'd',
          'Těstoviny carbonara',
          category: 'Těstoviny a rýže',
          minutes: 20,
        ),
        recipe('e', 'Omeleta se šunkou a sýrem', category: 'Vaječná jídla'),
        recipe('f', 'Kulajda s vejcem', category: 'Polévky', minutes: 20),
      ];
      for (var day = 1; day <= 10; day++) {
        final morning = recommendFor(all, DateTime(2026, 12, day, 7))!;
        expect(['b', 'e'], contains(morning.id));
      }
      final light = [
        ...recipes,
        recipe(
          'g',
          'Kuřecí prsa na páře',
          category: 'Drůbež a králík',
          minutes: 30,
        ).copyWith(tags: const ['Dietní']),
      ];
      // 5. 12. 2026 je lichý seed → lehké jídlo.
      expect(recommendFor(light, DateTime(2026, 12, 5, 12))!.id, 'g');
    });

    test('marinády, dipy ani pomazánky k obědu, těstoviny ne ke kávě', () {
      final all = [
        recipe('m', 'Dijon a rozmarýn', category: 'Marinády', minutes: 10),
        recipe('n', 'Česnekový dip', category: 'Dipy', minutes: 5),
        recipe('o', 'Dýňová pomazánka', category: 'Lahůdky', minutes: 15),
        recipe('p', 'Špagety', category: 'Těstoviny a rýže', minutes: 30),
        recipe('q', 'Bábovka', category: 'Sladká jídla a dezerty'),
        recipe('r', 'Guláš', category: 'Hovězí maso', minutes: 150),
      ];
      for (var day = 1; day <= 28; day++) {
        String at(int hour) =>
            recommendFor(all, DateTime(2027, 2, day, hour))!.id;
        expect(['p', 'r'], contains(at(10)));
        expect(at(12), 'p', reason: 'guláš se v poledne už nestihne');
        expect(at(15), 'q');
        expect(at(19), 'p');
        expect(at(23), 'o');
      }
      // Nic vhodného: raději jiné jídlo než marináda.
      final few = [all.first, all[4]];
      expect(recommendFor(few, DateTime(2027, 2, 1, 12))!.id, 'q');
    });

    test('nedávno vařené vynechá a ze dne na den střídá', () {
      final all = [
        for (var i = 0; i < 6; i++)
          recipe('k$i', 'Jídlo $i', category: 'Těstoviny a rýže', minutes: 30),
      ];
      final seen = {
        for (var day = 1; day <= 6; day++)
          recommendFor(all, DateTime(2027, 2, day, 12))!.id,
      };
      expect(seen, hasLength(6), reason: 'šest dní, šest různých jídel');
      for (var day = 10; day <= 20; day++) {
        final now = DateTime(2027, 2, day, 12);
        final cooked = [
          for (final r in all)
            r.id == 'k0' || r.id == 'k1'
                ? r.copyWith(lastCookedAt: DateTime(2027, 2, day - 3, 18))
                : r,
        ];
        expect(['k0', 'k1'], isNot(contains(recommendFor(cooked, now)!.id)));
      }
      // Když se vařilo všechno, raději zopakuje, než aby neporadil nic.
      final one = [all.first.copyWith(lastCookedAt: DateTime(2027, 2, 1))];
      expect(recommendFor(one, DateTime(2027, 2, 2, 12))!.id, 'k0');
    });

    test('po včerejším kuřeti nenabídne zase kuře', () {
      final now = DateTime(2027, 2, 10, 12);
      final all = [
        recipe(
          'a',
          'Kuře na paprice',
          category: 'Drůbež a králík',
          minutes: 60,
        ).copyWith(lastCookedAt: DateTime(2027, 2, 9, 18)),
        recipe('b', 'Kuřecí řízky', category: 'Drůbež a králík', minutes: 40),
        recipe('c', 'Špagety', category: 'Těstoviny a rýže', minutes: 30),
      ];
      expect(recommendFor(all, now)!.id, 'c');
      expect(
        hinkulinMemoryLine(all, now),
        'Včera bylo na stole: Kuře na paprice. Příště navrhnu něco jiného.',
      );
      expect(hinkulinMemoryLine(all, DateTime(2027, 2, 20)), isNull);
      expect(
        hinkulinRecentContext(all, now),
        contains('Kuře na paprice (včera)'),
      );
    });

    test('je stálé během části dne a vynechá smazané', () {
      final a = recommendFor(recipes, DateTime(2026, 12, 2, 12, 1));
      final b = recommendFor(recipes, DateTime(2026, 12, 2, 13, 50));
      expect(a!.id, b!.id);
      expect(recommendFor(const [], DateTime(2026)), isNull);
    });
  });

  test('kontext pro AI obsahuje recept, množství a krok', () {
    final r = recipe(
      'x',
      'Svíčková',
      steps: const [
        RecipeStep(id: '1', instruction: 'Opeč maso.'),
        RecipeStep(id: '2', instruction: 'Podlij vývarem.'),
      ],
    );
    final text = hinkulinContext(recipe: r, servings: 6, stepIndex: 1);
    expect(text, contains('Svíčková'));
    expect(text, contains('6'));
    expect(text, contains('kroku 2 z 2'));
    expect(text, contains('Podlij vývarem.'));
    expect(hinkulinContext(), isEmpty);
  });

  group('hlas', () {
    test('stejnou větu si nechá namluvit jen jednou', () async {
      final backend = _FakeVoice();
      final played = <String>[];
      final voice = HinkulinVoice(
        backend,
        play: (url) async => played.add(url),
      );
      await voice.say('Ahoj!');
      await voice.say('Ahoj!');
      await voice.say('  ');
      expect(backend.asked, ['Ahoj!']);
      expect(played, ['url:Ahoj!', 'url:Ahoj!']);
    });

    test('po 20 hodinách si řekne o nový odkaz', () async {
      final backend = _FakeVoice();
      var now = DateTime(2026, 12, 22, 8);
      final voice = HinkulinVoice(
        backend,
        play: (_) async {},
        clock: () => now,
      );
      await voice.say('Ahoj!');
      now = now.add(const Duration(hours: 5));
      await voice.say('Ahoj!');
      expect(backend.asked, ['Ahoj!']);
      now = now.add(const Duration(hours: 16));
      await voice.say('Ahoj!');
      expect(backend.asked, ['Ahoj!', 'Ahoj!']);
    });

    test('chyba serveru nic nerozbije', () async {
      final voice = HinkulinVoice(_FakeVoice(fail: true), play: (_) async {});
      await voice.say('Ahoj');
    });

    test('novější věta přebije starší, která ještě čeká', () async {
      final backend = _FakeVoice(delay: true);
      final played = <String>[];
      final voice = HinkulinVoice(
        backend,
        play: (url) async => played.add(url),
      );
      final first = voice.say('První');
      final second = voice.say('Druhá');
      backend.release();
      await Future.wait([first, second]);
      expect(played, ['url:Druhá']);
    });

    test('doporučení řekne úvod a pak název receptu', () async {
      final backend = _FakeVoice();
      final played = <String>[];
      final voice = HinkulinVoice(
        backend,
        play: (url) async => played.add(url),
      );
      await voice.sayRecipe('K obědu bych dal:', 'r1');
      expect(played, ['url:K obědu bych dal:', 'url:recept:r1']);
    });

    test('server zná všechny hlášky a úvody (nic dalšího nenamluví)', () {
      final ts = File('supabase/functions/hinkulin-voice/lines.ts')
          .readAsStringSync();
      final all = [
        for (final l in hinkulinLines.values) ...l,
        for (final h in [6, 10, 12, 15, 19, 23])
          recommendIntro(DateTime(2026, 12, 2, h)),
        'Zatím tu nemáš žádné recepty. Přidej první a já poradím!',
      ];
      for (final line in all) {
        expect(ts.contains('"$line"'), isTrue, reason: line);
      }
    });

    test('hlas je ve výchozím nastavení zapnutý', () {
      expect(const HinkulinSettings().voice, isTrue);
    });
  });

  testWidgets('velikost se přizpůsobí displeji', (tester) async {
    late double cooking, chat;
    Future<void> measure(Size size) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size),
          child: Builder(
            builder: (context) {
              cooking = hinkulinSize(
                context,
                base: 130,
                widthShare: 0.33,
                heightShare: 0.17,
              );
              chat = hinkulinSize(
                context,
                base: 164,
                widthShare: 0.42,
                heightShare: 0.21,
                min: 110,
              );
              return const SizedBox();
            },
          ),
        ),
      );
    }

    await measure(const Size(412, 915)); // Galaxy S24 Ultra
    expect(cooking, 130);
    expect(chat, 164);
    await measure(const Size(320, 640)); // malý telefon
    expect(cooking, closeTo(105.6, 0.1));
    expect(chat, closeTo(134.4, 0.1));
    await measure(const Size(900, 1200)); // tablet – nepřeroste
    expect(cooking, 130);
    expect(chat, 164);
  });

  testWidgets('vypnutý Hinkulín se na domovské obrazovce neukáže', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'hinkulin.mode': 'off'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Column(
              children: [
                const HinkulinHeroFigure(),
                HinkulinHeroTip(recipes: [recipe('a', 'Guláš')]),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('hinkulin-home')), findsNothing);
    expect(find.byKey(const Key('hinkulin-recommend')), findsNothing);
  });

  testWidgets('nastavení přepne režim a uloží ho', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late WidgetRef captured;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Consumer(
            builder: (context, ref, _) {
              captured = ref;
              return const HinkulinSettingsScreen();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tichý'));
    await tester.pumpAndSettle();
    expect(captured.read(hinkulinSettingsProvider).mode, HinkulinMode.quiet);
    expect(prefs.getString('hinkulin.mode'), 'quiet');
  });
}

class _FakeVoice implements HinkulinVoiceBackend {
  _FakeVoice({this.fail = false, this.delay = false});

  final bool fail;
  final bool delay;
  final asked = <String>[];
  final _gate = Completer<void>();

  void release() => _gate.complete();

  @override
  Future<String> urlForLine(String line) async {
    asked.add(line);
    if (delay) await _gate.future;
    if (fail) throw StateError('down');
    return 'url:$line';
  }

  @override
  Future<String> urlForRecipe(String recipeId) async {
    asked.add('recept:$recipeId');
    if (fail) throw StateError('down');
    return 'url:recept:$recipeId';
  }
}
