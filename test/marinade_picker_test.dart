import 'package:hinkredience/core/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/recipe_marinades.dart';
import 'package:hinkredience/features/recipes/marinade_picker_sheet.dart';

import 'support.dart';

void main() {
  final memphis = sampleRecipe(
    id: 'ribs',
    title: 'Memphis Dust',
    category: 'Marinády',
  ).copyWith(tags: ['Maso: Vepřové', 'Úprava: Pomalé pečení']);
  final paprika = sampleRecipe(
    id: 'pork',
    title: 'Uzená papriková',
    category: 'Marinády',
  ).copyWith(tags: ['Maso: Vepřové', 'Úprava: Kontaktní gril']);
  final fish = sampleRecipe(
    id: 'fish',
    title: 'Losos s miso',
    category: 'Marinády',
  ).copyWith(tags: ['Maso: Ryby', 'Úprava: Trouba']);
  final dish = paprika.copyWith(category: 'Maso');
  final deleted = paprika.copyWith(deletedAt: DateTime.utc(2026));

  test('podmínky se kombinují a vyloučí hotová jídla i koš', () {
    final catalog = [memphis, paprika, fish, dish, deleted];
    expect(marinadeChoices(catalog, marinadeMeats), ['Ryby', 'Vepřové']);
    expect(selectMarinades(catalog, meat: 'veprove').map((r) => r.id), [
      'ribs',
      'pork',
    ]);
    expect(
      selectMarinades(
        catalog,
        meat: 'Vepřové',
        method: 'Kontaktní gril',
      ).map((r) => r.id),
      ['pork'],
    );
    expect(
      selectMarinades(catalog, meat: 'Ryby', method: 'Pomalé pečení'),
      isEmpty,
    );
  });

  testWidgets('výběr masa a úpravy otevře správnou uloženou marinádu', (
    tester,
  ) async {
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                selected = await showMarinadePickerSheet(context, [
                  memphis,
                  paprika,
                  fish,
                ]);
              },
              child: const Text('Vybrat'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Vybrat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Všechna masa a ryby'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vepřové').last);
    await tester.pumpAndSettle();
    expect(find.text('Losos s miso'), findsNothing);
    await tester.tap(find.text('Všechny způsoby'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kontaktní gril').last);
    await tester.pumpAndSettle();
    expect(find.text('Memphis Dust'), findsNothing);
    await tester.tap(find.text('Uzená papriková'));
    await tester.pumpAndSettle();
    expect(selected, 'pork');
  });
}
