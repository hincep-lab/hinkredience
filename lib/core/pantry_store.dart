import 'package:shared_preferences/shared_preferences.dart';

/// Zásoby „Co mám doma“ a data spotřeby, oddělené podle účtu.
///
/// Každý účet (nebo režim bez účtu) má vlastní klíče, takže po přepnutí
/// účtu v tomtéž telefonu nikdo neuvidí zásoby druhého.
///
/// Starší verze ukládaly zásoby společně pro celé zařízení
/// (`pantry_items`, `pantry.expiry.v1.<surovina>`). Ty se jednou převezmou
/// do prvního účtu, který zásoby otevře, a nikdy se nesmažou. Ostatní účty
/// začínají s prázdnými zásobami.
class PantryStore {
  PantryStore(this._prefs, String? userId) : owner = userId ?? 'local';

  final SharedPreferences _prefs;
  final String owner;

  static const legacyItemsKey = 'pantry_items';
  static const legacyOwnerKey = 'pantry.legacy_owner';
  static String legacyDateKey(String item) =>
      'pantry.expiry.v1.${item.toLowerCase()}';

  String get _prefix => 'pantry.v2.$owner.';
  String get _itemsKey => '${_prefix}items';
  String _dateKey(String item) => '${_prefix}expiry.${item.toLowerCase()}';

  /// Suroviny tohoto účtu (při prvním otevření převezme starší data).
  List<String> loadItems() {
    _adoptLegacy();
    return List.of(_prefs.getStringList(_itemsKey) ?? const <String>[]);
  }

  /// Data spotřeby jako `YYYY-MM-DD` pro zadané suroviny.
  Map<String, String> loadDates(Iterable<String> items) => {
    for (final item in items)
      if (_prefs.getString(_dateKey(item)) case final String date)
        if (DateTime.tryParse(date) != null) item: date,
  };

  Future<void> saveItems(List<String> items) =>
      _prefs.setStringList(_itemsKey, items);

  Future<void> setDate(String item, String day) =>
      _prefs.setString(_dateKey(item), day);

  Future<void> removeDate(String item) => _prefs.remove(_dateKey(item));

  void _adoptLegacy() {
    if (_prefs.containsKey(_itemsKey)) return;
    final legacy = _prefs.getStringList(legacyItemsKey);
    if (legacy == null) return;
    final claimed = _prefs.getString(legacyOwnerKey);
    if (claimed != null && claimed != owner) return;
    // Synchronní zápis do mezipaměti SharedPreferences; uložení na disk
    // proběhne na pozadí. Původní klíče zůstávají beze změny.
    _prefs.setString(legacyOwnerKey, owner);
    _prefs.setStringList(_itemsKey, List.of(legacy));
    for (final item in legacy) {
      final date = _prefs.getString(legacyDateKey(item));
      if (date != null) _prefs.setString(_dateKey(item), date);
    }
  }
}
