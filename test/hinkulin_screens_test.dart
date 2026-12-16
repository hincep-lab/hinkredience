// Snímky Hinkulína na obrazovkách (chat, vaření) na velkém a malém
// telefonu a s klávesnicí. Ukládají se do build/screenshots (v CI artefakt
// a větev screenshots). Test zároveň selže, kdyby něco přeteklo.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/app_config.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/app_theme.dart';
import 'package:hinkredience/core/material.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_chat.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _recipe = Recipe(
  id: 'r1',
  title: 'Hovězí na cibulce s rýží',
  servings: 4,
  steps: const [
    RecipeStep(id: 's1', instruction: 'Maso nakrájejte na nudličky.'),
    RecipeStep(id: 's2', instruction: 'Zprudka je opečte na oleji a vyndejte.'),
  ],
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Future<void> _settleFrames(WidgetTester tester) async {
  // Animace se dekódují mimo falešný čas testu.
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _shot(
  WidgetTester tester, {
  required String name,
  required Size logical,
  required Widget child,
  double keyboard = 0,
}) async {
  const dpr = 2.0;
  tester.view.physicalSize = logical * dpr;
  tester.view.devicePixelRatio = dpr;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard * dpr);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appConfigProvider.overrideWithValue(AppConfig.load(prefs)),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          home: child,
        ),
      ),
    ),
  );
  await _settleFrames(tester);
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  File('build/screenshots/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!);
  // Pryč s obrazovkou, ať se zastaví časovače animací.
  await tester.pumpWidget(const SizedBox());
}

/// Obrazovka vaření zjednodušeně: text kroku, suroviny, minutka a pod tím
/// Hinkulín – kontrola, že nic nepřekrývá.
Widget _cooking() => Scaffold(
  appBar: AppBar(title: Text(_recipe.title)),
  body: ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
    children: [
      Text('Krok 2 z ${_recipe.steps.length}'),
      const SizedBox(height: 12),
      Text(
        _recipe.steps[1].instruction,
        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 16),
      const Wrap(children: [Chip(label: Text('Olej · 3 lžíce'))]),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: () {}, child: const Text('Spustit časovač')),
      HinkulinCookingStrip(
        recipe: _recipe,
        stepIndex: 1,
        servings: 4,
        timerRunning: false,
        timerRinging: false,
      ),
    ],
  ),
);

Widget _chat() => Scaffold(
  // Jako modální panel: klávesnici řeší sám panel (odsazení dole).
  resizeToAvoidBottomInset: false,
  backgroundColor: Colors.black,
  body: Align(
    alignment: Alignment.bottomCenter,
    child: Material(
      color: const Color(0xFF1C1A17),
      child: HinkulinChatSheet(recipe: _recipe, servings: 4),
    ),
  ),
);

void main() {
  const s24 = Size(412, 891);
  const small = Size(320, 640);

  testWidgets('snímek: vaření s Hinkulínem (S24 Ultra)', (tester) async {
    await _shot(
      tester,
      name: 'hinkulin_cooking_s24',
      logical: s24,
      child: _cooking(),
    );
  });

  testWidgets('snímek: vaření s Hinkulínem (malý telefon)', (tester) async {
    await _shot(
      tester,
      name: 'hinkulin_cooking_small',
      logical: small,
      child: _cooking(),
    );
  });

  testWidgets('snímek: chat s Hinkulínem (S24 Ultra)', (tester) async {
    await _shot(
      tester,
      name: 'hinkulin_chat_s24',
      logical: s24,
      child: _chat(),
    );
  });

  testWidgets('snímek: chat s Hinkulínem (malý telefon)', (tester) async {
    await _shot(
      tester,
      name: 'hinkulin_chat_small',
      logical: small,
      child: _chat(),
    );
  });

  testWidgets('snímek: chat s klávesnicí (malý telefon)', (tester) async {
    await _shot(
      tester,
      name: 'hinkulin_chat_keyboard',
      logical: small,
      keyboard: 260,
      child: _chat(),
    );
  });

  testWidgets('domů: Hinkulín vedle pozdravu nepřesahuje hlavičku', (
    tester,
  ) async {
    await _shot(
      tester,
      name: 'hinkulin_home_hero',
      logical: small,
      child: const Scaffold(
        body: Align(
          alignment: Alignment.topRight,
          child: SizedBox(width: 120, height: 158, child: HinkulinHeroFigure()),
        ),
      ),
    );
  });
}
