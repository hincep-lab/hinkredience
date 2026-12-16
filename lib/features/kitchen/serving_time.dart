import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/kitchen_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_colors.dart';
import '../../core/formatters.dart';
import '../../core/kitchen_math.dart' show yieldLabel;
import '../../core/material.dart';
import '../../core/widgets.dart';
import '../../data/kitchen_docs.dart';
import '../../data/recipe.dart';

/// Délka se vždy počítá z receptu včetně pečení, odležení a kynutí.
/// Plán drží datum a hodiny v místním čase, start se může posunout na včerejšek.
DateTime? cookingStart(DateTime serveAt, int totalMinutes) => totalMinutes <= 0
    ? null
    : serveAt.subtract(Duration(minutes: totalMinutes));

String clockText(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String startCaption(DateTime serveAt, int total) {
  final start = cookingStart(serveAt, total);
  if (start == null) return 'V receptu chybí celkový čas';
  final day = dayKey(start) == dayKey(serveAt) ? '' : '${formatDate(start)} ';
  return 'Začni $day'
      'v ${clockText(start)}';
}

/// Oddělené lokální nastavení. Nevyžaduje migraci ani přepis poznámky
/// ve sdíleném plánu. Starší klient stále vidí stejný recept, porce i poznámku.
class ServingTimes extends Notifier<Map<String, int>> {
  String get _prefix =>
      'servingMinute.v1.${ref.read(sessionProvider).userId ?? 'local'}.';

  @override
  Map<String, int> build() {
    ref.watch(sessionProvider.select((s) => s.userId));
    final prefs = ref.watch(sharedPreferencesProvider);
    final prefix = _prefix;
    return {
      for (final k in prefs.getKeys().where((k) => k.startsWith(prefix)))
        if (prefs.get(k) case final int m)
          if (m >= 0 && m < 1440) k.substring(prefix.length): m,
    };
  }

  Future<bool> put(String id, int? minutes) async {
    if (minutes != null && (minutes < 0 || minutes >= 1440)) return false;
    final prefs = ref.read(sharedPreferencesProvider);
    final prefix = _prefix;
    final ok = minutes == null
        ? await prefs.remove('$prefix$id')
        : await prefs.setInt('$prefix$id', minutes);
    if (!ok || !ref.mounted || _prefix != prefix) return false;
    final next = {...state};
    if (minutes == null) {
      next.remove(id);
    } else {
      next[id] = minutes;
    }
    state = next;
    return true;
  }
}

final servingTimesProvider = NotifierProvider<ServingTimes, Map<String, int>>(
  ServingTimes.new,
);

DateTime? servingTime(MealPlanEntry entry, Map<String, int> times) {
  final day = DateTime.tryParse(entry.day);
  final m = times[entry.id];
  if (day == null || m == null || m < 0 || m >= 1440) return null;
  return DateTime(day.year, day.month, day.day, m ~/ 60, m % 60);
}

Future<void> pickServingTime(
  BuildContext context,
  WidgetRef ref,
  MealPlanEntry entry,
  Recipe recipe,
) async {
  final existing = servingTime(entry, ref.read(servingTimesProvider));
  final picked = await showTimePicker(
    context: context,
    helpText: 'V kolik má být jídlo na stole?',
    initialTime: existing == null
        ? TimeOfDay(
            hour: switch (entry.mealType) {
              MealType.breakfast => 8,
              MealType.lunch => 12,
              _ => 18,
            },
            minute: 0,
          )
        : TimeOfDay.fromDateTime(existing),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
  if (picked == null || !context.mounted) return;
  final ok = await ref
      .read(servingTimesProvider.notifier)
      .put(entry.id, picked.hour * 60 + picked.minute);
  if (!context.mounted) return;
  final at = servingTime(entry, ref.read(servingTimesProvider));
  if (!ok || at == null) {
    showMessage(context, 'Čas se nepodařilo uložit.');
    return;
  }
  showMessage(
    context,
    '${startCaption(at, recipe.effectiveTotalMinutes)} · na stole v ${clockText(at)}',
  );
}

/// Dnešní plán i s přechodem přímo na počet porcí vybraný v plánu.
class TodayTable extends ConsumerWidget {
  const TodayTable({super.key, required this.recipes});

  final List<Recipe> recipes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateTime.now();
    final week = ref.watch(weekPlanProvider(weekStart(today))).value;
    if (week == null) return const SizedBox.shrink();
    final entries = week.where((e) => e.day == dayKey(today)).toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    final times = ref.watch(servingTimesProvider);
    entries.sort((a, b) {
      final order = MealType.all
          .indexOf(a.mealType)
          .compareTo(MealType.all.indexOf(b.mealType));
      return order != 0
          ? order
          : (times[a.id] ?? 1440).compareTo(times[b.id] ?? 1440);
    });
    final byId = {for (final recipe in recipes) recipe.id: recipe};
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: HkCard(
        padding: const EdgeInsets.fromLTRB(12, 4, 8, 6),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Dnes na stole',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go(Routes.plan),
                  child: const Text('Můj plán'),
                ),
              ],
            ),
            for (final entry in entries)
              () {
                final r = byId[entry.recipeId];
                final at = servingTime(entry, times);
                final caption = [
                  MealType.label(entry.mealType),
                  if (r != null)
                    yieldLabel(entry.servings ?? r.servings, r.yieldUnit),
                  if (at != null) clockText(at),
                  if (at != null && r != null)
                    startCaption(at, r.effectiveTotalMinutes),
                ].join(' · ');
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(r?.title ?? entry.title),
                  subtitle: Text(caption),
                  onTap: () {
                    if (r == null) {
                      context.go(Routes.plan);
                    } else {
                      context.push(Routes.recipe(r.id));
                    }
                  },
                  trailing: r == null || r.steps.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Vařit podle plánu',
                          onPressed: () => context.push(
                            Routes.cook(r.id, servings: entry.servings),
                          ),
                          icon: const Icon(
                            Icons.play_circle_outline_rounded,
                            color: AppColors.copperGold,
                          ),
                        ),
                );
              }(),
          ],
        ),
      ),
    );
  }
}
