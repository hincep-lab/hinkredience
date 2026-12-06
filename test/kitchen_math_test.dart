import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/kitchen_math.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/core/ratios.dart';

void main() {
  group('množství v postupu podle porcí', () {
    test('přepočítá gramy, mililitry, lžíce i kusy', () {
      expect(
        scaleAmountsInText('Kuskus zalij vodou s 3 g soli.', 2),
        'Kuskus zalij vodou s 6 g soli.',
      );
      expect(
        scaleAmountsInText('Na 15 ml oleje opékej kuře 5–6 minut.', 2),
        'Na 30 ml oleje opékej kuře 5–6 minut.',
      );
      expect(scaleAmountsInText('Přidej 2–3 lžíce mouky.', 2), contains('4–6'));
      expect(
        scaleAmountsInText('Smíchej 500 g masa.', 3),
        'Smíchej 1,5 kg masa.',
      );
      expect(
        scaleAmountsInText('Přidej 2 stroužky česneku.', 0.5),
        'Přidej 1 stroužek česneku.',
      );
    });

    test('skloňuje počty u běžných slov', () {
      expect(
        scaleAmountsInText('Na 6 plátků chleba.', 0.5),
        'Na 3 plátky chleba.',
      );
      expect(
        scaleAmountsInText('Rozšlehej 6 vajec.', 0.5),
        'Rozšlehej 3 vejce.',
      );
      // Jiný pád („lžící“) zůstává.
      expect(
        scaleAmountsInText('Smíchej s 1 lžící oleje.', 2),
        'Smíchej s 2 lžící oleje.',
      );
    });

    test('časy, teploty, rozměry a procenta nechá být', () {
      const text =
          'Peč 25 minut na 200 °C, maso nakrájej na kostky 2 cm, smetana 33 %.';
      expect(scaleAmountsInText(text, 2), text);
      expect(scaleAmountsInText('Vař 10–12 minut.', 2), 'Vař 10–12 minut.');
      expect(scaleAmountsInText('Rozděl na 3 části.', 2), 'Rozděl na 3 části.');
    });

    test('beze změny porcí text nemění', () {
      expect(scaleAmountsInText('s 3 g soli', 1), 's 3 g soli');
    });
  });

  group('nepřepočítané množství', () {
    test('zobrazí se přesně, jak bylo zadané', () {
      expect(formatAmount(800, 'g'), '800 g');
      expect(formatAmount(0.25, 'l'), '0,25 l');
      expect(formatAmount(2, 'ks'), '2 ks');
      expect(formatAmount(3, ''), '3');
      expect(formatAmount(null, 'špetka'), 'špetka');
      expect(
        formatAmount(1.3, 'lžíce'),
        '1,3 lžíce',
        reason: 'neobvyklá hodnota se nezaokrouhluje na zlomek',
      );
    });

    test('lžíce a kusy se píšou kuchyňským zlomkem', () {
      expect(formatAmount(0.5, 'lžičky'), '½ lžičky');
      expect(formatAmount(1.5, 'lžíce'), '1 ½ lžíce');
      expect(formatAmount(0.25, 'hrnku'), '¼ hrnku');
      expect(formatAmount(0.75, 'ks'), '¾ ks');
    });
  });

  group('inteligentní zaokrouhlování gramáží', () {
    test('krok roste s množstvím', () {
      expect(formatAmount(250, 'g', factor: 4 / 3), '335 g');
      expect(formatAmount(7, 'g', factor: 1.5), '11 g');
      expect(formatAmount(7, 'g', factor: 0.5), '3,5 g');
      expect(formatAmount(1, 'g', factor: 0.25), '0,3 g');
      expect(formatAmount(330, 'ml', factor: 2.5), '830 ml');
      expect(roundMetric(283.33), 285);
      expect(roundMetric(1283.33), 1280);
      expect(roundMetric(2633), 2650);
      expect(roundMetric(0.04), 0.1, reason: 'nikdy na nulu');
    });

    test('gramy a kilogramy, mililitry a litry se převádějí', () {
      expect(formatAmount(800, 'g', factor: 1.5), '1,2 kg');
      expect(formatAmount(1.2, 'kg', factor: 0.5), '600 g');
      expect(formatAmount(2, 'kg', factor: 1.5), '3 kg');
      expect(formatAmount(1.25, 'kg', factor: 2), '2,5 kg');
      expect(formatAmount(0.25, 'l', factor: 3), '750 ml');
      expect(formatAmount(500, 'ml', factor: 3), '1,5 l');
    });

    test('dkg a dl zůstávají v jednotce uživatele', () {
      expect(formatAmount(2, 'dl', factor: 1.5), '3 dl');
      expect(formatAmount(15, 'dkg', factor: 1.5), '23 dkg');
    });
  });

  group('kuchyňské zlomky', () {
    test('přepočet lžic a hrnků', () {
      expect(formatAmount(1, 'lžíce', factor: 0.5), '½ lžíce');
      expect(formatAmount(1, 'lžíce', factor: 1 / 3), '⅓ lžíce');
      expect(formatAmount(2, 'lžíce', factor: 0.75), '1 ½ lžíce');
      expect(formatAmount(1, 'lžička', factor: 0.25), '¼ lžička');
      expect(formatAmount(1, 'hrnek', factor: 1.75), '1 ¾ hrnek');
      expect(formatAmount(1, 'ČL', factor: 0.5), '½ ČL');
      expect(formatAmount(3, 'lžíce', factor: 5), '15 lžíce');
    });

    test('formatFraction', () {
      expect(formatFraction(0.5), '½');
      expect(formatFraction(0.33), '⅓');
      expect(formatFraction(0.66), '⅔');
      expect(formatFraction(2), '2');
      expect(formatFraction(2.97), '3');
      expect(formatFraction(1.26), '1 ¼');
      expect(formatFraction(0.02), '⅛', reason: 'nikdy nula');
      expect(formatFraction(0.3, halvesOnly: true), '½');
      expect(formatFraction(12.4), '12');
    });
  });

  group('vejce a kusové suroviny', () {
    test('vejce po polovinách, polovina se nezaokrouhlí bez vysvětlení', () {
      expect(formatAmount(2, 'ks', factor: 2, name: 'vejce'), '4 ks');
      expect(
        formatAmount(3, 'ks', factor: 1.5, name: 'Vejce'),
        '4 ½ ks (4 celá + ½ rozšlehaného)',
      );
      expect(
        formatAmount(3, 'vejce', factor: 1.5),
        '4 ½ vejce (4 celá + ½ rozšlehaného)',
      );
      expect(
        formatAmount(3, 'ks', factor: 0.5, name: 'Vejce'),
        '1 ½ ks (1 celé + ½ rozšlehaného)',
      );
      expect(
        formatAmount(4, 'ks', factor: 1.375, name: 'Vejce'),
        '5 ½ ks (5 celých + ½ rozšlehaného)',
      );
      expect(
        formatAmount(1, 'ks', factor: 0.25, name: 'Vejce'),
        '½ ks (rozšlehejte 1 a použijte polovinu, přesně 0,3)',
      );
      expect(
        formatAmount(3, 'ks', factor: 4 / 3, name: 'Vejce'),
        '4 ks',
        reason: '4,0 je celé číslo',
      );
      expect(
        formatAmount(2, 'ks', factor: 1.3, name: 'žloutky'),
        '2 ½ ks (2 celé + ½ rozšlehaného)',
      );
      expect(formatAmount(4, '', factor: 1.5, name: 'žloutky'), '6');
    });

    test('ostatní kusy jdou po polovinách a nikdy na nulu', () {
      expect(formatAmount(1, 'ks', factor: 1.5, name: 'Cibule'), '1 ½ ks');
      expect(
        formatAmount(3, 'stroužky', factor: 0.5, name: 'česnek'),
        '1 ½ stroužky',
      );
      expect(formatAmount(1, 'ks', factor: 0.25, name: 'Citron'), '½ ks');
      expect(formatAmount(2, 'ks', factor: 0.7, name: 'Mrkev'), '1 ½ ks');
      expect(formatAmount(12, 'ks', factor: 1.5, name: 'Knedlíky'), '18 ks');
    });

    test('rozpoznání vajec a druhu jednotky', () {
      expect(isEggLike('Vaječné žloutky'), isTrue);
      expect(isEggLike('Hovězí'), isFalse);
      expect(isEggLike('Svejkovice'), isFalse);
      expect(unitKind('čl'), UnitKind.measure);
      expect(unitKind('cl'), UnitKind.volume);
      expect(unitKind('l'), UnitKind.volume);
      expect(unitKind('lžic'), UnitKind.measure);
      expect(unitKind('balení'), UnitKind.count);
      expect(unitKind(''), UnitKind.count);
      expect(unitKind('cm'), UnitKind.other);
    });
  });

  group('rozsahy v poznámkách', () {
    test('přepočítají se obě meze', () {
      expect(scaleRangesInText('nebo 2–3 lžíce', 2), 'nebo 4–6 lžíce');
      expect(
        scaleRangesInText('podle chuti 10–15 g', 1.5),
        'podle chuti 15–23 g',
      );
      expect(scaleRangesInText('800–900 g', 2), '1,6–1,8 kg');
      expect(scaleRangesInText('2 až 3 ks', 0.5), '1–1 ½ ks');
      expect(scaleRangesInText('2-3', 2, fallbackUnit: 'stroužky'), '4–6');
      expect(
        scaleRangesInText('2–3 větší', 2, fallbackUnit: 'ks'),
        '4–6 větší',
      );
      expect(scaleRangesInText('1–2 ks', 0.5, name: 'vejce'), '½–1 ks');
    });

    test('čas, teplota a rozměry se nemění', () {
      expect(
        scaleRangesInText('péct 10–15 minut při 160–170 °C', 2),
        'péct 10–15 minut při 160–170 °C',
      );
      expect(
        scaleRangesInText('plátky 3–4 mm silné', 3),
        'plátky 3–4 mm silné',
      );
      expect(
        scaleRangesInText('nechat 2–3 hodiny, přidat 1–2 lžíce', 2),
        'nechat 2–3 hodiny, přidat 2–4 lžíce',
      );
    });

    test('ve volném textu jen rozsahy se známou jednotkou', () {
      expect(
        scaleRangesInText('verze 2–3 a 1–2 lžíce cukru', 2, requireUnit: true),
        'verze 2–3 a 2–4 lžíce cukru',
      );
    });

    test('bez přepočtu zůstává text beze změny', () {
      expect(scaleRangesInText('beze změny 2–3', 1), 'beze změny 2–3');
    });
  });

  test(
    'palačinky na kusy: 12 ks → 18, 10 a 8 ks, vejce se nezaokrouhlí potichu',
    () {
      // Recept: 12 palačinek, 3 vejce, 500 ml mléka. Přepočet je poměr kusů.
      String eggs(double pieces) =>
          formatAmount(3, 'ks', factor: pieces / 12, name: 'Vejce');
      expect(eggs(18), '4 ½ ks (4 celá + ½ rozšlehaného)');
      expect(eggs(8), '2 ks');
      expect(eggs(10), '2 ½ ks (2 celá + ½ rozšlehaného)');
      expect(eggs(12), '3 ks');
      expect(formatAmount(500, 'ml', factor: 18 / 12, name: 'Mléko'), '750 ml');
      expect(yieldLabel(18, 'ks'), '18 ks');
      // Dvě porce polévky ze čtyř: porce se dělí stejně.
      expect(formatAmount(2, 'ks', factor: 2 / 4, name: 'Vejce'), '1 ks');
      expect(yieldLabel(2, 'porce'), '2 porce');
    },
  );

  test('výtěžnost slovy', () {
    expect(yieldLabel(1, ''), '1 porce');
    expect(yieldLabel(4, 'porce'), '4 porce');
    expect(yieldLabel(5, ''), '5 porcí');
    expect(yieldLabel(2.5, ''), '2,5 porce');
    expect(yieldLabel(12, 'ks'), '12 ks');
    expect(YieldUnit.normalize('Kusy'), 'ks');
    expect(YieldUnit.normalize(null), 'porce');
    expect(YieldUnit.normalize('cokoli'), 'porce');
  });

  test('varianty výnosu: jednotky a popisky', () {
    expect(yieldLabel(1, 'l'), '1 l');
    expect(yieldLabel(0.5, 'l'), '0,5 l');
    expect(yieldLabel(600, 'g'), '600 g');
    expect(yieldLabel(55, 'ks'), '55 ks');
    expect(yieldLabel(10, 'porce'), '10 porcí');
    expect(YieldUnit.normalizeVariant('kusů'), 'ks');
    expect(YieldUnit.normalizeVariant('Litry'), 'l');
    expect(YieldUnit.normalizeVariant('hrnky'), isNull);
    expect(YieldUnit.step('l'), 0.25);
    expect(YieldUnit.step('ks'), 1);
    // Hlavní výnos zůstává jen porce/kusy (starší verze aplikace).
    expect(YieldUnit.normalize('l'), 'porce');
  });

  test(
    'suroviny u kroku: uložené přiřazení, posun pořadí, smazaná surovina',
    () {
      const all = [
        Ingredient(id: 'a', name: 'Brambory'),
        Ingredient(id: 'b', name: 'Sůl', note: 'do náplně'),
        Ingredient(id: 'c', name: 'Sůl', note: 'do vody'),
      ];
      const step = RecipeStep(
        id: 's',
        instruction: 'Vařte ve slané vodě.',
        ingredientRefs: [StepIngredientRef(index: 2, name: 'Sůl')],
      );
      expect(stepIngredients(step, all).map((i) => i.id), ['c']);
      // Pořadí se změnilo (smazané brambory): najde se podle názvu.
      expect(
        resolveIngredientRefs(const [
          StepIngredientRef(index: 0, name: 'Brambory'),
          StepIngredientRef(index: 5, name: 'Mrkev'),
        ], all.sublist(1)).map((i) => i.id),
        isEmpty,
      );
      expect(
        resolveIngredientRefs(const [
          StepIngredientRef(index: 3, name: 'Brambory'),
        ], all).map((i) => i.id),
        ['a'],
      );
      // Prázdné přiřazení = krok bez surovin; null = odhad z textu.
      expect(
        stepIngredients(
          step.copyWith(ingredientRefs: const <StepIngredientRef>[]),
          all,
        ),
        isEmpty,
      );
      expect(
        stepIngredients(
          const RecipeStep(id: 'x', instruction: 'Uvařte brambory.'),
          all,
        ).map((i) => i.id),
        ['a'],
      );
      expect(ingredientRefsFor([all[2], all[0]], all), const [
        StepIngredientRef(index: 0, name: 'Brambory'),
        StepIngredientRef(index: 2, name: 'Sůl'),
      ]);
      // Uložení a načtení receptu.
      final json = step.toJson();
      expect(RecipeStep.fromJson(json).ingredientRefs, step.ingredientRefs);
      expect(
        RecipeStep.fromJson(const {'id': 'y', 'instruction': 'x'})
            .ingredientRefs,
        isNull,
      );
    },
  );
}
