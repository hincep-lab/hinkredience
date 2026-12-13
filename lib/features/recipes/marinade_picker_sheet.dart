import '../../core/material.dart';
import '../../core/recipe_marinades.dart';
import '../../data/recipe.dart';

Future<String?> showMarinadePickerSheet(
  BuildContext context,
  List<Recipe> catalog, {
  Recipe? current,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => _MarinadePicker(catalog: catalog, current: current),
);

class _MarinadePicker extends StatefulWidget {
  const _MarinadePicker({required this.catalog, this.current});
  final List<Recipe> catalog;
  final Recipe? current;

  @override
  State<_MarinadePicker> createState() => _MarinadePickerState();
}

class _MarinadePickerState extends State<_MarinadePicker> {
  String? _meat;
  String? _method;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = widget.current;
    final meats = marinadeChoices(widget.catalog, marinadeMeats);
    final methods = marinadeChoices(widget.catalog, marinadeMethods);
    final results = selectMarinades(
      widget.catalog,
      meat: _meat,
      method: _method,
    );
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text('Hodí se k', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            if (current != null) ...[
              Text(current.title, style: theme.textTheme.titleMedium),
              if (marinadeMeats(current).isNotEmpty)
                Text('Maso: ${marinadeMeats(current).join(', ')}'),
              if (marinadeMethods(current).isNotEmpty)
                Text('Úprava: ${marinadeMethods(current).join(', ')}'),
              const Divider(height: 24),
            ],
            const Text('Vyber maso a způsob úpravy.'),
            const SizedBox(height: 12),
            _choice(
              label: 'Druh masa',
              all: 'Všechna masa a ryby',
              value: _meat,
              choices: meats,
              update: (value) => setState(() => _meat = value),
            ),
            const SizedBox(height: 8),
            _choice(
              label: 'Způsob úpravy',
              all: 'Všechny způsoby',
              value: _method,
              choices: methods,
              update: (value) => setState(() => _method = value),
            ),
            const SizedBox(height: 14),
            if (results.isEmpty)
              const Text('Pro tuhle kombinaci tu zatím není uložená marináda.')
            else ...[
              Text(
                'Nalezené marinády: ${results.length}',
                style: theme.textTheme.titleSmall,
              ),
              for (final recipe in results)
                ListTile(
                  key: ValueKey('marinade-match-${recipe.id}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(recipe.title),
                  subtitle: recipe.description.trim().isEmpty
                      ? null
                      : Text(recipe.description),
                  trailing: recipe.id == current?.id
                      ? const Icon(
                          Icons.check_rounded,
                          semanticLabel: 'Tento recept',
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.pop(
                    context,
                    recipe.id == current?.id ? null : recipe.id,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _choice({
    required String label,
    required String all,
    required String? value,
    required List<String> choices,
    required ValueChanged<String?> update,
  }) => InputDecorator(
    decoration: InputDecoration(labelText: label),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        isExpanded: true,
        value: value ?? '',
        items: [
          DropdownMenuItem(value: '', child: Text(all)),
          for (final choice in choices)
            DropdownMenuItem(value: choice, child: Text(choice)),
        ],
        onChanged: (selected) => update(selected == '' ? null : selected),
      ),
    ),
  );
}
