import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/material.dart';
import 'package:hinkredience/features/recipes/recipe_link_picker.dart';

import 'support.dart';

void main() {
  testWidgets('výběr hledá napříč kategoriemi a blokuje koš a duplicity', (
    tester,
  ) async {
    const self = '11111111-1111-4111-8111-111111111111';
    const linked = '22222222-2222-4222-8222-222222222222';
    const available = '33333333-3333-4333-8333-333333333333';
    const deletedId = '44444444-4444-4444-8444-444444444444';
    String? selected;
    final recipes = [
      sampleRecipe(id: self, title: 'Aktuální recept'),
      sampleRecipe(id: linked, title: 'Již přidaný'),
      sampleRecipe(id: available, title: 'Česnekové těsto', category: 'Těsta'),
      sampleRecipe(
        id: deletedId,
        title: 'Smazaný',
      ).copyWith(deletedAt: DateTime.utc(2026)),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                selected = await showRecipeLinkPicker(
                  context,
                  recipes,
                  currentId: self,
                  excludedIds: [linked],
                );
              },
              child: const Text('Vybrat'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Vybrat'));
    await tester.pumpAndSettle();
    expect(find.text('Aktuální recept'), findsNothing);
    expect(find.text('Již přidaný'), findsNothing);
    expect(find.text('Smazaný'), findsNothing);
    await tester.enterText(
      find.byKey(const Key('recipe-link-search')),
      'cesnek',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('recipe-link-choice-$available')),
    );
    await tester.pumpAndSettle();
    expect(selected, available);
  });
}
