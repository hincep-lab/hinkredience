import 'package:flutter_test/flutter_test.dart';
import 'package:hinkredience/core/pantry_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SharedPreferences> prefs(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  test('Jeden účet nevidí zásoby ani data spotřeby druhého', () async {
    final p = await prefs({});
    final pavel = PantryStore(p, 'pavel');
    await pavel.saveItems(['smetana', 'kuře']);
    await pavel.setDate('smetana', '2026-12-20');

    final martinka = PantryStore(p, 'martinka');
    expect(martinka.loadItems(), isEmpty);
    expect(martinka.loadDates(['smetana']), isEmpty);

    await martinka.saveItems(['mléko']);
    expect(PantryStore(p, 'pavel').loadItems(), ['smetana', 'kuře']);
    expect(PantryStore(p, 'pavel').loadDates(['smetana', 'kuře']), {
      'smetana': '2026-12-20',
    });
    expect(PantryStore(p, 'martinka').loadItems(), ['mléko']);
  });

  test(
    'Starší společné zásoby převezme jen první účet a nesmažou se',
    () async {
      final p = await prefs({
        PantryStore.legacyItemsKey: <String>['žebra', 'brambory'],
        PantryStore.legacyDateKey('žebra'): '2026-12-18',
      });
      final first = PantryStore(p, 'pavel');
      expect(first.loadItems(), ['žebra', 'brambory']);
      expect(first.loadDates(['žebra', 'brambory']), {'žebra': '2026-12-18'});

      // Druhý účet starší data nedostane.
      expect(PantryStore(p, 'martinka').loadItems(), isEmpty);

      // Původní klíče zůstaly beze změny.
      expect(p.getStringList(PantryStore.legacyItemsKey), [
        'žebra',
        'brambory',
      ]);
      expect(p.getString(PantryStore.legacyDateKey('žebra')), '2026-12-18');

      // Další úprava se starší kopie nedotkne a převzetí se neopakuje.
      await first.saveItems(['brambory']);
      expect(PantryStore(p, 'pavel').loadItems(), ['brambory']);
    },
  );

  test('Režim bez účtu má vlastní zásoby oddělené od přihlášeného', () async {
    final p = await prefs({});
    await PantryStore(p, null).saveItems(['vejce']);
    expect(PantryStore(p, 'pavel').loadItems(), isEmpty);
    expect(PantryStore(p, null).loadItems(), ['vejce']);
  });
}
