import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/app/app_config.dart';
import 'package:hinkredience/app/providers.dart';
import 'package:hinkredience/core/material.dart';
import 'package:hinkredience/data/recipe.dart';
import 'package:hinkredience/features/hinkulin/hinkulin_chat.dart';
import 'package:hinkredience/features/more/friday_shortcut.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

class _LocalSession extends SessionController {
  @override
  Session build() => const Session(userId: 'owner');
  void use(String userId) => state = Session(userId: userId);
}

void main() {
  test('zkratka přijímá pouze čistý odkaz na osobní chat v ChatGPT', () {
    expect(
      fridayChatUri(
        ' https://chatgpt.com/dots?id=test-dot~personal&message_id=ignored#abc ',
      ),
      Uri.parse('https://chatgpt.com/dots?id=test-dot~personal'),
    );
    for (final input in [
      'https://chatgpt.com.evil.example/dots?id=dot',
      'https://chatgpt.com@evil.example/dots?id=dot',
      'https://other@chatgpt.com/dots?id=dot',
      'https://chatgpt.com:444/dots?id=dot',
      'http://chatgpt.com/dots?id=dot',
      'https://chatgpt.com/share/example',
      'https://chatgpt.com/dots?id=one&id=two',
      'https://chatgpt.com/dots?id=%2F',
      'https://chatgpt.com/dots?id=%FF',
      'https://chatgpt.com/dots',
      'javascript:alert(1)',
    ]) {
      expect(fridayChatUri(input), isNull, reason: input);
    }
  });

  testWidgets('Hinkulín vaří offline, osobní chat zůstává oddělený', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final session = _LocalSession();
    final opened = <Uri>[];
    final recipe = sampleRecipe(title: 'Zkušební řezy').copyWith(
      servings: 24,
      yieldUnit: 'ks',
      ingredients: const [
        Ingredient(id: 'i1', name: 'Tvaroh', quantity: 750, unit: 'g'),
        Ingredient(id: 'i2', name: 'Vejce', quantity: 6, unit: 'ks'),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appConfigProvider.overrideWithValue(AppConfig.load(prefs)),
          sessionProvider.overrideWith(() => session),
          fridayChatLauncherProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
        child: MaterialApp(
          home: Scaffold(body: HinkulinChatSheet(recipe: recipe, servings: 16)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hinkulin-half-recipe')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tvaroh: 375 g'), findsOneWidget);
    expect(find.textContaining('Vejce: 3 ks'), findsOneWidget);
    expect(opened, isEmpty);

    final friday = find.byKey(const Key('hinkulin-open-friday'));
    await tester.tap(friday);
    await tester.pumpAndSettle();
    final input = find.byKey(const Key('friday-chat-link'));
    await tester.enterText(input, 'https://example.com/dots?id=test-dot');
    await tester.tap(find.text('Uložit zkratku'));
    await tester.pumpAndSettle();
    expect(
      find.text('Vlož odkaz na osobní chat na chatgpt.com.'),
      findsOneWidget,
    );
    expect(opened, isEmpty);

    await tester.enterText(
      input,
      'https://chatgpt.com/dots?id=test-dot~personal&message_id=ignore',
    );
    await tester.tap(find.text('Uložit zkratku'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    await tester.tap(friday);
    await tester.pumpAndSettle();
    expect(opened, [
      Uri.parse('https://chatgpt.com/dots?id=test-dot~personal'),
    ]);

    session.use('family-member');
    await tester.pumpAndSettle();
    await tester.tap(friday);
    await tester.pumpAndSettle();
    expect(find.text('Zkratka na Friday'), findsOneWidget);
    expect(opened.length, 1);
    expect(prefs.getKeys(), isNot(contains('local.fridayChat.family-member')));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
