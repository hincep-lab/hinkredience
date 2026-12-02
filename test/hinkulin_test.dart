import 'dart:io';
import 'dart:math';

import 'package:hinkredience/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/app_theme.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_lines.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_logic.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_motion.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_rig.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_settings.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_settings_screen.dart';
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

  group('stavový automat', () {
    final t0 = DateTime(2026, 12, 2, 12);

    test('bez událostí stojí ve výchozí póze', () {
      expect(HinkulinMachine().pose(t0), HinkulinPose.idle);
    });

    test('dozvonění minutky má přednost před ťuknutím', () {
      final m = HinkulinMachine()..timerRinging = true;
      m.push(HinkulinEvent.tap, t0);
      expect(m.pose(t0), HinkulinPose.surprised);
    });

    test('ruční akce přebije běžící minutku a pak vyprší', () {
      final m = HinkulinMachine()..timerRunning = true;
      m.push(HinkulinEvent.tap, t0);
      expect(m.pose(t0), HinkulinPose.wave);
      expect(m.pose(t0.add(const Duration(seconds: 5))), HinkulinPose.timer);
    });

    test('nižší priorita nepřebije vyšší, dokud ta platí', () {
      final m = HinkulinMachine();
      m.push(HinkulinEvent.error, t0);
      m.push(HinkulinEvent.stepDone, t0.add(const Duration(seconds: 1)));
      expect(
        m.pose(t0.add(const Duration(seconds: 2))),
        HinkulinPose.surprised,
      );
    });

    test('čekání na AI = přemýšlí', () {
      final m = HinkulinMachine()..thinking = true;
      expect(m.pose(t0), HinkulinPose.thinking);
    });

    test('každá póza má svůj obrázek', () {
      final assets = {for (final p in HinkulinPose.values) p.asset};
      expect(assets.length, HinkulinPose.values.length);
      expect(HinkulinPose.thumbsUp.asset, 'assets/hinkulin/thumbs_up.webp');
    });
  });

  group('animace', () {
    test('každá póza se hýbe jen mírně a smyčka začíná i končí v klidu', () {
      for (final pose in HinkulinPose.values) {
        for (var i = 0; i <= 40; i++) {
          final m = loopMotion(pose, i / 40);
          expect(m.dx.abs(), lessThan(0.05), reason: '$pose');
          expect(m.dy.abs(), lessThan(0.12), reason: '$pose');
          expect(m.angle.abs(), lessThan(0.15), reason: '$pose');
          expect((m.scaleX - 1).abs(), lessThan(0.08), reason: '$pose');
          expect((m.scaleY - 1).abs(), lessThan(0.08), reason: '$pose');
        }
        for (final t in [0.0, 1.0]) {
          final m = loopMotion(pose, t);
          final off =
              m.dx.abs() +
              m.dy.abs() +
              m.angle.abs() +
              (m.scaleX - 1).abs() +
              (m.scaleY - 1).abs();
          expect(off, lessThan(0.01), reason: '$pose');
        }
        expect(loopPause(pose), greaterThan(Duration.zero));
      }
    });

    test('vrstvy rukou existují a hýbou se jen mírně', () {
      for (final entry in hinkulinRigs.entries) {
        expect(
          File(entry.value.base).existsSync(),
          isTrue,
          reason: '${entry.key}',
        );
        for (final part in entry.value.parts) {
          expect(File(part.asset).existsSync(), isTrue, reason: part.asset);
          final b = part.box;
          expect(b[0] < b[2] && b[1] < b[3], isTrue);
          expect(b.every((v) => v >= 0 && v <= 512), isTrue);
          for (var i = 0; i <= 20; i++) {
            final m = rigPoseAt(part, i / 20);
            expect(m.angle.abs(), lessThan(20 * pi / 180), reason: part.asset);
            expect(m.dy.abs(), lessThan(8), reason: part.asset);
            expect(m.opacity, inInclusiveRange(0, 1));
          }
          if (part.phase == 0 && part.motion != RigMotion.marks) {
            expect(rigPoseAt(part, 0).angle, closeTo(0, 1e-9));
          }
        }
      }
      for (var v = 0; v < waveVariants; v++) {
        for (var f = 0; f < waveFrames; f++) {
          expect(File(waveFrame(v, f)).existsSync(), isTrue);
        }
      }
      // Přemýšlení a leknutí mají ruce na obličeji – ty se nehýbou.
      expect(hinkulinRigs.containsKey(HinkulinPose.thinking), isFalse);
      expect(hinkulinRigs.containsKey(HinkulinPose.surprised), isFalse);
    });

    test('reakce na ťuknutí začíná a končí v klidu', () {
      for (final r in [0.0, 1.0]) {
        final m = reactMotion(r);
        expect([m.dx, m.dy, m.angle], [0, 0, 0]);
        expect([m.scaleX, m.scaleY], [1, 1]);
      }
      expect(reactMotion(0.2).scaleX, greaterThan(1));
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
