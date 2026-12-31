import '../../core/formatters.dart';
import '../../core/material.dart';
import '../../core/recipe_link_notes.dart';
import '../../data/recipe.dart';

/// Vybere libovolný dostupný recept bez omezení kategorií.
Future<String?> showRecipeLinkPicker(
  BuildContext context,
  List<Recipe> catalog, {
  required String currentId,
  required Iterable<String> excludedIds,
}) {
  final excluded = {currentId.toLowerCase(), ...excludedIds};
  final choices =
      catalog
          .where(
            (recipe) =>
                !recipe.isDeleted &&
                isLinkableRecipeId(recipe.id) &&
                !excluded.contains(recipe.id.toLowerCase()),
          )
          .toList()
        ..sort(
          (a, b) => foldForSearch(a.title).compareTo(foldForSearch(b.title)),
        );
  var query = '';
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final results = choices
            .where((recipe) => recipe.matches(query))
            .toList();
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Vyber navazující recept',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                  child: TextField(
                    key: const Key('recipe-link-search'),
                    decoration: const InputDecoration(
                      hintText: 'Hledej v kuchařce…',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onChanged: (value) => setState(() => query = value),
                  ),
                ),
                if (results.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Žádný další recept nenalezen.'),
                  )
                else
                  Expanded(
                    child: ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (context, index) {
                        final recipe = results[index];
                        return ListTile(
                          key: ValueKey('recipe-link-choice-${recipe.id}'),
                          leading: const Icon(Icons.restaurant_menu_rounded),
                          title: Text(recipe.title),
                          subtitle: Text(recipe.category),
                          trailing: const Icon(Icons.add_link_rounded),
                          onTap: () => Navigator.of(context).pop(recipe.id),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
