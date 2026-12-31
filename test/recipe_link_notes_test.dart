import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/recipe_link_notes.dart';
import 'package:hinkredience/data/recipe.dart';

import 'support.dart';

void main() {
  const marinade = '11111111-1111-4111-8111-111111111111';
  const dough = '22222222-2222-4222-8222-222222222222';

  test('odkazy se zachovají s normálními poznámkami a bez duplicit', () {
    final notes = withRecipeLinkNotes('Tip: odležet přes noc.', [
      marinade,
      dough,
      marinade,
      'https://example.com',
    ]);
    expect(recipeLinkIds(notes), [marinade, dough]);
    expect(recipeLinkFreeNotes(notes), 'Tip: odležet přes noc.');
    expect(withRecipeLinkNotes(notes, [dough]), contains(dough));
    expect(recipeLinkIds(withRecipeLinkNotes(notes, [dough])), [dough]);
    expect(withRecipeLinkNotes(notes, []), 'Tip: odležet přes noc.');
  });

  test('cizí URL a neplatné odkazy zůstávají obyčejným textem', () {
    const notes =
        'Navštiv https://example.com.\n'
        '[Navazující recept](hinkredience://recipe/neplatny)\n'
        'Poznámka uvnitř receptu.';
    expect(recipeLinkIds(notes), isEmpty);
    expect(recipeLinkFreeNotes(notes), notes);
  });

  test('běžný JSON receptu zachová odkazy, sdílený text není technický', () {
    final recipe = sampleRecipe().copyWith(
      notes: withRecipeLinkNotes('Výpek uchovej.', [marinade]),
    );
    final roundtrip = Recipe.fromJson(recipe.toJson());
    expect(recipeLinkIds(roundtrip.notes), [marinade]);
    expect(roundtrip.toShareText(), contains('Výpek uchovej.'));
    expect(roundtrip.toShareText(), isNot(contains('hinkredience://')));
  });
}
