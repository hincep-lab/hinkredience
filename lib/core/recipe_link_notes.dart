/// Navazující recepty se ukládají do existujících poznámek jako samostatné
/// interní odkazy. Zůstávají tak součástí synchronizace, historie, zálohy
/// i exportu, bez nové databázové migrace. Starší aplikace zobrazí prostý
/// odkaz, nová aplikace jej zobrazí jako tlačítko.
/// Název cíle se neukládá: vyhledá se až v dostupné kuchařce.
final _recipeLink = RegExp(
  r'^\[Navazující recept\]\(hinkredience://recipe/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\)$',
  caseSensitive: false,
);
final _recipeId = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

bool isLinkableRecipeId(String id) => _recipeId.hasMatch(id);

List<String> recipeLinkIds(String notes) => {
  for (final line in notes.split('\n'))
    if (_recipeLink.firstMatch(line.trim()) case final match?)
      match.group(1)!.toLowerCase(),
}.toList();

String recipeLinkFreeNotes(String notes) => notes
    .split('\n')
    .where((line) => !_recipeLink.hasMatch(line.trim()))
    .join('\n')
    .trim();

String withRecipeLinkNotes(String notes, Iterable<String> ids) {
  final clean = recipeLinkFreeNotes(notes);
  final unique = {
    for (final id in ids)
      if (isLinkableRecipeId(id)) id.toLowerCase(),
  };
  if (unique.isEmpty) return clean;
  return [
    if (clean.isNotEmpty) '$clean\n',
    for (final id in unique) '[Navazující recept](hinkredience://recipe/$id)',
  ].join('\n');
}
