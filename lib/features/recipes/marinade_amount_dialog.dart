import '../../core/material.dart';
import '../../core/formatters.dart';
import '../../core/kitchen_math.dart';
import '../../data/recipe.dart';

/// Zadá přesnou hmotnost (např. 1,625 kg), nebo počet dávek tam,
/// kde původní recept neurčuje hmotnost masa.
Future<double?> askMarinadeAmount(
  BuildContext context,
  Recipe recipe,
  double internal,
) async {
  final shown = await showDialog<double>(
    context: context,
    builder: (_) => _MarinadeAmountDialog(recipe: recipe, internal: internal),
  );
  return shown == null ? null : recipe.internalAmount(shown);
}

class _MarinadeAmountDialog extends StatefulWidget {
  const _MarinadeAmountDialog({required this.recipe, required this.internal});
  final Recipe recipe;
  final double internal;

  @override
  State<_MarinadeAmountDialog> createState() => _MarinadeAmountDialogState();
}

class _MarinadeAmountDialogState extends State<_MarinadeAmountDialog> {
  late final _input = TextEditingController(
    text: formatNumber(
      widget.recipe.displayAmount(widget.internal),
      decimals: 3,
    ),
  );

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  double? get _validValue {
    final value = parseQuantity(_input.text);
    return value != null && value.isFinite && value > 0 && value <= 100
        ? value
        : null;
  }

  void _submit() {
    final value = _validValue;
    if (value != null) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe;
    return AlertDialog(
      title: Text(recipe.amountInputLabel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const ValueKey('marinade-amount-input'),
            controller: _input,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: recipe.amountInputLabel,
              hintText: recipe.marinadeBaseKg != null ? '1,6' : '1',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Text(
            recipe.marinadeBaseKg != null
                ? 'Původní dávka: ${recipe.yieldText}. Suroviny se přepočítají poměrem hmotnosti masa.'
                : 'Tento recept nemá zadanou referenční hmotnost masa. Můžeš změnit počet dávek nebo doplnit hmotnost v úpravě receptu.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Zrušit'),
        ),
        FilledButton(
          onPressed: _validValue != null ? _submit : null,
          child: const Text('Přepočítat'),
        ),
      ],
    );
  }
}
