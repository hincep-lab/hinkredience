import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../core/app_colors.dart';
import '../../core/material.dart';
import '../../core/widgets.dart';

/// Přijme jen odkaz na osobní chat v ChatGPT. Nepřenáší zprávu, recept,
/// odkaz na jiný web ani další parametry z původní adresy.
Uri? fridayChatUri(String input) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host != 'chatgpt.com' ||
      uri.hasPort ||
      uri.userInfo.isNotEmpty ||
      (uri.path != '/dots' && uri.path != '/dots/')) {
    return null;
  }
  try {
    final ids = uri.queryParametersAll['id'];
    if (ids == null || ids.length != 1) return null;
    final id = ids.single;
    if (!RegExp(r'^[A-Za-z0-9_~-]{1,200}$').hasMatch(id)) return null;
    return Uri.https('chatgpt.com', '/dots', {'id': id});
  } on FormatException {
    return null;
  }
}

String _shortcutKey(String? userId) => 'local.fridayChat.${userId ?? 'guest'}';

final fridayChatLauncherProvider = Provider<Future<bool> Function(Uri)>(
  (_) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

Future<void> openFridayChat(BuildContext context, WidgetRef ref) async {
  final prefs = ref.read(sharedPreferencesProvider);
  final key = _shortcutKey(ref.read(sessionProvider).userId);
  final uri = fridayChatUri(prefs.getString(key) ?? '');
  if (uri == null) {
    await configureFridayChat(context, ref);
    return;
  }
  var opened = false;
  try {
    opened = await ref.read(fridayChatLauncherProvider)(uri);
  } on PlatformException {
    opened = false;
  }
  if (!opened && context.mounted) {
    showMessage(context, 'ChatGPT se nepodařilo otevřít.');
  }
}

/// Osobní odkaz je jen v nastavení tohoto zařízení a přihlášeného profilu.
Future<void> configureFridayChat(BuildContext context, WidgetRef ref) async {
  final prefs = ref.read(sharedPreferencesProvider);
  final userId = ref.read(sessionProvider).userId;
  final key = _shortcutKey(userId);
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _FridayLinkDialog(existing: prefs.getString(key)),
  );
  if (result == null || !context.mounted) return;
  if (ref.read(sessionProvider).userId != userId) return;
  final ok = result.isEmpty
      ? await prefs.remove(key)
      : await prefs.setString(key, result);
  if (!context.mounted) return;
  showMessage(
    context,
    !ok
        ? 'Nastavení se nepodařilo uložit.'
        : result.isEmpty
        ? 'Zkratka byla odebrána.'
        : 'Zkratka uložená v tomto zařízení.',
  );
}

class _FridayLinkDialog extends StatefulWidget {
  const _FridayLinkDialog({this.existing});

  final String? existing;

  @override
  State<_FridayLinkDialog> createState() => _FridayLinkDialogState();
}

class _FridayLinkDialogState extends State<_FridayLinkDialog> {
  final _form = GlobalKey<FormState>();
  late final _link = TextEditingController(text: widget.existing);

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState?.validate() != true) return;
    Navigator.of(context).pop(fridayChatUri(_link.text).toString());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Zkratka na Friday'),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Vlož odkaz na svůj osobní chat s Friday. Otevře se v ChatGPT; '
              'HINKredience do něj neposílá recept ani tvoje zprávy.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('friday-chat-link'),
              controller: _link,
              keyboardType: TextInputType.url,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _save(),
              validator: (value) => fridayChatUri(value ?? '') == null
                  ? 'Vlož odkaz na osobní chat na chatgpt.com.'
                  : null,
              decoration: const InputDecoration(labelText: 'Odkaz na chat'),
            ),
          ],
        ),
      ),
    ),
    actions: [
      if (widget.existing != null)
        TextButton(
          onPressed: () => Navigator.of(context).pop(''),
          child: const Text('Odebrat odkaz'),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Zrušit'),
      ),
      FilledButton(onPressed: _save, child: const Text('Uložit zkratku')),
    ],
  );
}
