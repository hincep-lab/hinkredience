import '../../core/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/kitchen_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../data/ai_models.dart';
import '../../data/recipe.dart';
import '../ai/ai_common.dart';
import '../ai/draft_review_screen.dart';
import '../more/friday_shortcut.dart';
import 'hinkulin_logic.dart';
import 'hinkulin_settings.dart';
import 'hinkulin_voice.dart';
import 'hinkulin_widgets.dart';

/// Otevře textový chat s Hinkulínem. S receptem předá jen recept, porce
/// a aktuální krok. Bez AI (vypnutá, chyba, offline) nabídne základní
/// rady, které AI nepotřebují.
Future<void> showHinkulinChat(
  BuildContext context, {
  Recipe? recipe,
  double? servings,
  int? stepIndex,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: AppColors.backgroundSecondary,
  builder: (_) => HinkulinChatSheet(
    recipe: recipe,
    servings: servings,
    stepIndex: stepIndex,
  ),
);

class _Message {
  const _Message(
    this.text, {
    required this.mine,
    this.proposal,
    this.summary,
    this.recipes = const [],
    this.salesLink = false,
  });

  final String text;
  final bool mine;
  final RecipeDraft? proposal;
  final String? summary;

  /// Recepty z kuchařky, které jde z bubliny rovnou otevřít.
  final List<Recipe> recipes;

  /// Pod odpovědí je tlačítko na „Jídla z akcí“.
  final bool salesLink;
}

class HinkulinChatSheet extends ConsumerStatefulWidget {
  const HinkulinChatSheet({
    super.key,
    this.recipe,
    this.servings,
    this.stepIndex,
  });

  final Recipe? recipe;
  final double? servings;
  final int? stepIndex;

  @override
  ConsumerState<HinkulinChatSheet> createState() => _HinkulinChatSheetState();
}

class _HinkulinChatSheetState extends ConsumerState<HinkulinChatSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _lines = HinkulinLinePicker();
  final _director = HinkulinDirector();
  final _messages = <_Message>[];
  String? _conversationId;

  /// Hinkulín se v AI chatu už jednou představil.
  static const _introducedKey = 'hinkulin.introduced';
  bool _sending = false;
  HinkulinVoice? _voice;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    if (widget.recipe == null) {
      _director.push(HinkulinEvent.greet);
    } else {
      _director.playClip('cookbook', 20);
    }
    _messages.add(
      _Message(
        widget.recipe == null
            ? _lines.pick(daySlotOf(now).name)!
            : _lines.pick('recept')!,
        mine: false,
      ),
    );
    _voice = ref.read(hinkulinVoiceProvider);
    final first = _messages.first.text;
    WidgetsBinding.instance.addPostFrameCallback((_) => _voice?.say(first));
  }

  @override
  void dispose() {
    _voice?.stop();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _aiReady {
    final settings = ref.read(hinkulinSettingsProvider);
    return settings.useAi &&
        ref.read(aiEnabledProvider) &&
        ref.read(aiServiceProvider) != null;
  }

  /// Přidá Hinkulínovu zprávu. Nahlas jen pevné hlášky ([speak]).
  void _say(String text, {HinkulinEvent? event, bool speak = false}) {
    setState(() {
      if (event != null) _director.push(event);
      _messages.add(_Message(text, mine: false));
    });
    _scrollDown();
    if (speak) _voice?.say(text);
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    final service = ref.read(aiServiceProvider);
    if (text.isEmpty || _sending) return;
    if (service == null || !_aiReady) {
      // Bez AI Hinkulín poradí z vlastní kuchařky.
      _input.clear();
      setState(() => _messages.add(_Message(text, mine: true)));
      _answerOffline(text);
      return;
    }
    _input.clear();
    setState(() {
      _messages.add(_Message(text, mine: true));
      _sending = true;
      _director
        ..push(HinkulinEvent.thinking)
        ..waiting = true;
    });
    _scrollDown();
    final about = hinkulinContext(
      recipe: widget.recipe,
      servings: widget.servings,
      stepIndex: widget.stepIndex,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    final introduced = prefs.getBool(_introducedKey) ?? false;
    final sales = asksAboutSales(text);
    var salesContext = '';
    if (sales) {
      try {
        final offers = await ref
            .read(priceOffersProvider.future)
            .timeout(const Duration(seconds: 8));
        salesContext = hinkulinSalesContext(offers, DateTime.now());
      } on Object {
        salesContext = hinkulinSalesContext(const [], DateTime.now());
      }
      if (!mounted) return;
    }
    final message = [
      if (_conversationId == null)
        hinkulinRules(
          name: ref.read(settingsProvider).greetingName,
          introduced: introduced,
        )
      else
        hinkulinFollowUp,
      if (about.isNotEmpty) about,
      if (salesContext.isNotEmpty) salesContext,
      'Otázka: $text',
    ].join('\n\n');
    try {
      final reply = await service.chat(
        message: message,
        conversationId: _conversationId,
        // Recept se přikládá jen k první zprávě, pak už ho AI zná.
        recipe: _conversationId == null ? widget.recipe : null,
      );
      if (!mounted) return;
      _conversationId = reply.conversationId;
      // Představí se jen jednou; pak se případný úvod z odpovědi odstraní.
      final replyText = introduced
          ? stripHinkulinIntro(reply.reply)
          : reply.reply;
      if (!introduced) await prefs.setBool(_introducedKey, true);
      if (!mounted) return;
      setState(() {
        _director
          ..waiting = false
          ..push(
            reply.recipe == null
                ? HinkulinEvent.answered
                : HinkulinEvent.proposal,
          );
        _messages.add(
          _Message(
            replyText,
            mine: false,
            proposal: reply.recipe,
            summary: reply.changeSummary,
            salesLink: sales,
          ),
        );
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _director.waiting = false);
      // Technická chyba se do chatu nepíše; v ladicím výpisu zůstane.
      debugPrint('Hinkulín AI: ${aiErrorText(error)}');
      final busy = switch (error) {
        AiException(code: 'ai_busy') =>
          'AI je teď přetížená, zkus to prosím za minutu znovu.',
        AiException(code: 'ai_quota') =>
          'Dnešní bezplatný limit AI je vyčerpaný, zítra to půjde zase.',
        _ => null,
      };
      _answerOffline(text, aiFailed: true, reason: busy);
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollDown();
    }
  }

  /// Odpověď bez AI: najde k otázce recepty v kuchařce.
  void _answerOffline(String text, {bool aiFailed = false, String? reason}) {
    final recipes = ref.read(recipesProvider).value ?? const <Recipe>[];
    if (asksAboutSales(text)) {
      setState(() {
        _director.push(HinkulinEvent.answered);
        _messages.add(
          _Message(
            '${reason ?? ''} Jídla z aktuálních akcí najdeš tady.'.trim(),
            mine: false,
            salesLink: true,
          ),
        );
      });
      _scrollDown();
      return;
    }
    final found = hinkulinFindRecipes(recipes, text);
    final intro = reason != null
        ? '$reason '
        : aiFailed
        ? 'AI mi teď neodpovídá, tak jsem hledal v kuchařce. '
        : '';
    if (found.isEmpty && reason != null) {
      _say(reason, event: HinkulinEvent.error);
      return;
    }
    if (found.isEmpty) {
      _say(
        '${intro}K „$text“ v kuchařce nic nemám. Zkus jiné slovo, třeba '
                'surovinu nebo název jídla.'
            .trim(),
        event: HinkulinEvent.error,
      );
      return;
    }
    setState(() {
      _director.push(HinkulinEvent.answered);
      _messages.add(
        _Message(
          '${intro}V kuchařce mám ${found.length == 1 ? 'tohle' : 'tyhle recepty'}. '
          'Ťukni a otevřu.',
          mine: false,
          recipes: found,
        ),
      );
    });
    _scrollDown();
  }

  void _openRecipe(Recipe r) {
    Navigator.of(context).pop();
    context.push(Routes.recipe(r.id));
  }

  void _openProposal(_Message message) {
    final draft = message.proposal;
    if (draft == null) return;
    final recipeId = widget.recipe?.id;
    // Návrh se jen zobrazí. Uložit ho může až uživatel na další obrazovce
    // a původní recept se nepřepíše (vznikne nová verze).
    context.push(
      Routes.draft,
      extra: DraftReviewArgs(
        proposal: DraftProposal(recipe: draft, summary: message.summary ?? ''),
        targetRecipeId: recipeId,
        heading: recipeId == null ? 'Návrh receptu' : 'Návrh úpravy',
      ),
    );
  }

  void _recommend() {
    final recipes = ref.read(recipesProvider).value ?? const <Recipe>[];
    final now = DateTime.now();
    final recipe = recommendFor(recipes, now);
    if (recipe == null) {
      _say(
        'Zatím tu nemáš žádné recepty. Přidej první a já poradím!',
        speak: true,
      );
      return;
    }
    _say('${recommendIntro(now)} ${recipe.title}. Ťukni dole a otevřu ho.');
    _voice?.sayRecipe(recommendIntro(now), recipe.id);
    setState(() => _director.playClip('point_down', 30));
    setState(() => _recommended = recipe);
  }

  void _halfRecipe(Recipe recipe) {
    final half = recipe.servings / 2;
    final lines = [
      for (final item in recipe.ingredients)
        if (item.quantity != null)
          '${item.nameLabel(fromServings: recipe.servings, toServings: half)}: '
              '${item.amountLabel(fromServings: recipe.servings, toServings: half)}',
    ];
    if (lines.isEmpty) return;
    _say(
      [
        'Polovina původního receptu „${recipe.title}“:',
        ...lines,
        'Rozměr plechu, teplotu ani čas pečení nepřepočítávám.',
      ].join('\n'),
    );
  }

  Recipe? _recommended;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(hinkulinSettingsProvider);
    final ai = _aiReady;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    // V chatu je Hinkulín hlavní postava (o 70 % větší než dřív). Když je
    // otevřená klávesnice, zmenší se, aby zůstalo místo na zprávy.
    final figure = bottom > 0
        ? 96.0
        : hinkulinSize(
            context,
            base: 164,
            widthShare: 0.42,
            heightShare: 0.21,
            min: 110,
          );
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: figure),
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    builder: (context, size, _) => HinkulinStage(
                      director: _director,
                      size: size,
                      backdrop: AppColors.backgroundSecondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Hinkulín',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _sending
                              ? 'Přemýšlí…'
                              : ai
                              ? (widget.recipe == null
                                    ? 'Zeptej se na cokoli o vaření'
                                    : 'Ptej se k receptu ${widget.recipe!.title}')
                              : 'Poradím z tvé kuchařky',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (bottom == 0)
                          TextButton.icon(
                            key: const Key('hinkulin-open-friday'),
                            onPressed: () => openFridayChat(context, ref),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 15,
                            ),
                            label: const Text('Otevřít Friday'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 16),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  if (widget.recipe case final recipe?
                      when recipe.servings > 0 &&
                          recipe.ingredients.any(
                            (item) => item.quantity != null,
                          ))
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ActionChip(
                        key: const Key('hinkulin-half-recipe'),
                        avatar: const Icon(Icons.scale_outlined, size: 16),
                        label: const Text('Půl receptu'),
                        onPressed: () => _halfRecipe(recipe),
                      ),
                    ),
                  for (final m in _messages) _bubble(m),
                  if (_sending)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  _quick(
                    'Dej mi tip',
                    () => _say(
                      _lines.pick('tip')!,
                      event: HinkulinEvent.tip,
                      speak: true,
                    ),
                  ),
                  if (settings.jokes)
                    _quick(
                      'Řekni vtip',
                      () => _say(
                        _lines.pick('vtip')!,
                        event: HinkulinEvent.joke,
                        speak: true,
                      ),
                    ),
                  if (widget.recipe == null) _quick('Co uvařit?', _recommend),
                  if (_recommended case final r?)
                    _quick('Otevřít ${r.title}', () => _openRecipe(r)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('hinkulin-input'),
                      controller: _input,
                      enabled: !_sending,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: ai
                            ? 'Napiš Hinkulínovi…'
                            : 'Co hledáš? Třeba špagety, kuře…',
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Odeslat',
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quick(String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ActionChip(
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      onPressed: _sending ? null : onTap,
    ),
  );

  Widget _bubble(_Message m) {
    final bubble = Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      constraints: const BoxConstraints(maxWidth: 520),
      decoration: BoxDecoration(
        color: m.mine
            ? AppColors.copper.withValues(alpha: 0.22)
            : AppColors.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(m.text, style: const TextStyle(fontSize: 15.5)),
          if (m.salesLink)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: OutlinedButton.icon(
                key: const Key('hinkulin-open-sales'),
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push(Routes.saleRecipes);
                },
                icon: const Icon(Icons.local_offer_outlined, size: 18),
                label: const Text('Jídla z akcí'),
              ),
            ),
          for (final r in m.recipes)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: OutlinedButton.icon(
                key: Key('hinkulin-open-${r.id}'),
                onPressed: () => _openRecipe(r),
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: Text(
                  r.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          if (m.proposal != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _openProposal(m),
              icon: const Icon(Icons.fact_check_outlined),
              label: Text(
                widget.recipe == null
                    ? 'Zobrazit návrh receptu'
                    : 'Zobrazit návrh úpravy',
              ),
            ),
          ],
        ],
      ),
    );
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: bubble,
    );
  }
}
