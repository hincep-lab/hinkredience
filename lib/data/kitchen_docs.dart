import 'dart:math' as math;

import '../core/cook_timer.dart';
import 'recipe.dart';

export '../core/cook_timer.dart' show CookTimer, CookTimers;

/// Druhy záznamů v tabulce `docs`.
abstract final class DocKind {
  static const session = 'cooking_session';
  static const plan = 'meal_plan';
  static const shopping = 'shopping_item';
  static const shoppingList = 'shopping_list';
  static const wish = 'meal_wish';
  static const receipt = 'price_receipt';
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

String? _iso(DateTime? value) => value?.toUtc().toIso8601String();

List<String> _strings(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is String && item.trim().isNotEmpty) item,
];

// ------------------------------------------------------------------ vaření

/// Stav vaření (shodný se sloupcem `cooking_sessions.status` na serveru).
abstract final class SessionStatus {
  static const inProgress = 'in_progress';
  static const paused = 'paused';
  static const finished = 'finished';
  static const cancelled = 'cancelled';
}

/// Jedno vaření: rozpracované (režim Vaříme spolu) i dokončené (zápis
/// v kuchařském deníku).
class CookingSession {
  const CookingSession({
    required this.id,
    required this.recipeTitle,
    required this.cookedAt,
    required this.updatedAt,
    this.recipeId,
    this.versionNumber,
    this.status = SessionStatus.finished,
    this.servings,
    this.stepIndex = 0,
    this.activeSeconds = 0,
    this.resumedAt,
    this.timers = const [],
    this.actualMinutes,
    this.actualTemperatures = const [],
    this.photos = const [],
    this.rating,
    this.notes = '',
    this.wentWell = '',
    this.toImprove = '',
  });

  final String id;
  final String? recipeId;

  /// Název receptu v době vaření – zůstane, i kdyby byl recept smazán.
  final String recipeTitle;

  /// Verze receptu, podle které se vařilo.
  final int? versionNumber;
  final String status;

  /// Datum vaření.
  final DateTime cookedAt;
  final DateTime updatedAt;

  /// Počet porcí / kusů, na který se vařilo.
  final double? servings;

  // --- průběh režimu Vaříme spolu
  final int stepIndex;

  /// Čistý čas vaření nasbíraný před posledním pozastavením.
  final int activeSeconds;

  /// Od kdy vaření právě běží; `null`, když je pozastavené nebo skončilo.
  final DateTime? resumedAt;
  final List<CookTimer> timers;

  // --- výsledek
  final int? actualMinutes;
  final List<String> actualTemperatures;

  /// Fotky hotového jídla.
  final List<RecipePhoto> photos;
  final double? rating;
  final String notes;
  final String wentWell;
  final String toImprove;

  bool get isOpen =>
      status == SessionStatus.inProgress || status == SessionStatus.paused;
  bool get isFinished => status == SessionStatus.finished;

  /// Čistý čas vaření bez přestávek.
  int elapsedSeconds(DateTime now) =>
      activeSeconds +
      (resumedAt == null
          ? 0
          : math.max(0, now.difference(resumedAt!).inSeconds));

  static const _keep = Object();

  CookingSession copyWith({
    Object? recipeId = _keep,
    String? recipeTitle,
    Object? versionNumber = _keep,
    String? status,
    DateTime? cookedAt,
    DateTime? updatedAt,
    Object? servings = _keep,
    int? stepIndex,
    int? activeSeconds,
    Object? resumedAt = _keep,
    List<CookTimer>? timers,
    Object? actualMinutes = _keep,
    List<String>? actualTemperatures,
    List<RecipePhoto>? photos,
    Object? rating = _keep,
    String? notes,
    String? wentWell,
    String? toImprove,
  }) => CookingSession(
    id: id,
    recipeId: identical(recipeId, _keep) ? this.recipeId : recipeId as String?,
    recipeTitle: recipeTitle ?? this.recipeTitle,
    versionNumber: identical(versionNumber, _keep)
        ? this.versionNumber
        : versionNumber as int?,
    status: status ?? this.status,
    cookedAt: cookedAt ?? this.cookedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    servings: identical(servings, _keep) ? this.servings : servings as double?,
    stepIndex: stepIndex ?? this.stepIndex,
    activeSeconds: activeSeconds ?? this.activeSeconds,
    resumedAt: identical(resumedAt, _keep)
        ? this.resumedAt
        : resumedAt as DateTime?,
    timers: timers ?? this.timers,
    actualMinutes: identical(actualMinutes, _keep)
        ? this.actualMinutes
        : actualMinutes as int?,
    actualTemperatures: actualTemperatures ?? this.actualTemperatures,
    photos: photos ?? this.photos,
    rating: identical(rating, _keep) ? this.rating : rating as double?,
    notes: notes ?? this.notes,
    wentWell: wentWell ?? this.wentWell,
    toImprove: toImprove ?? this.toImprove,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'recipe_id': ?recipeId,
    'recipe_title': recipeTitle,
    'version_number': ?versionNumber,
    'status': status,
    'cooked_at': _iso(cookedAt),
    'updated_at': _iso(updatedAt),
    'servings': ?servings,
    'step_index': stepIndex,
    'active_seconds': activeSeconds,
    'resumed_at': ?_iso(resumedAt),
    'timers': [for (final timer in timers) timer.toJson()],
    'actual_minutes': ?actualMinutes,
    'actual_temperatures': actualTemperatures,
    'photos': [for (final photo in photos) photo.toJson()],
    'rating': ?rating,
    'notes': notes,
    'went_well': wentWell,
    'to_improve': toImprove,
  };

  factory CookingSession.fromJson(Map<String, dynamic> json) {
    final fallback = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return CookingSession(
      id: json['id'] as String? ?? '',
      recipeId: json['recipe_id'] as String?,
      recipeTitle: json['recipe_title'] as String? ?? '',
      versionNumber: (json['version_number'] as num?)?.toInt(),
      status: json['status'] as String? ?? SessionStatus.finished,
      cookedAt: _date(json['cooked_at']) ?? fallback,
      updatedAt: _date(json['updated_at']) ?? fallback,
      servings: (json['servings'] as num?)?.toDouble(),
      stepIndex: (json['step_index'] as num?)?.toInt() ?? 0,
      activeSeconds: (json['active_seconds'] as num?)?.toInt() ?? 0,
      resumedAt: _date(json['resumed_at']),
      timers: [
        if (json['timers'] is List)
          for (final item in json['timers'] as List)
            if (item is Map)
              CookTimer.fromJson(Map<String, dynamic>.from(item)),
      ],
      actualMinutes: (json['actual_minutes'] as num?)?.toInt(),
      actualTemperatures: _strings(json['actual_temperatures']),
      photos: [
        if (json['photos'] is List)
          for (final item in json['photos'] as List)
            if (item is Map && item['id'] is String)
              RecipePhoto.fromJson(Map<String, dynamic>.from(item)),
      ],
      rating: (json['rating'] as num?)?.toDouble(),
      notes: json['notes'] as String? ?? '',
      wentWell: json['went_well'] as String? ?? '',
      toImprove: json['to_improve'] as String? ?? '',
    );
  }
}

// -------------------------------------------------------------- plán jídel

/// Druh jídla v plánu (shodné se sloupcem `meal_plans.meal_type`).
abstract final class MealType {
  static const breakfast = 'breakfast';
  static const lunch = 'lunch';
  static const dinner = 'dinner';

  static const all = [breakfast, lunch, dinner];

  static String label(String type) => switch (type) {
    breakfast => 'Snídaně',
    lunch => 'Oběd',
    _ => 'Večeře',
  };
}

/// Den ve tvaru `2026-11-15` – bez času a časového pásma.
String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Pondělí týdne, do kterého [date] patří.
DateTime weekStart(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

/// Jedno naplánované jídlo.
class MealPlanEntry {
  const MealPlanEntry({
    required this.id,
    required this.day,
    required this.mealType,
    required this.updatedAt,
    this.recipeId,
    this.title = '',
    this.note = '',
    this.servings,
    this.ownerId,
    this.householdId,
  });

  final String id;

  /// Den ve tvaru [dayKey].
  final String day;
  final String mealType;
  final String? recipeId;

  /// Název jídla (u receptu jeho název v době plánování).
  final String title;
  final String note;

  /// Na kolik porcí / kusů se má vařit (`null` = podle receptu).
  final double? servings;

  /// Kdo jídlo naplánoval a s jakou domácností je plán sdílený (ze serveru).
  final String? ownerId;
  final String? householdId;
  final DateTime updatedAt;

  MealPlanEntry copyWith({
    String? day,
    String? mealType,
    String? recipeId,
    String? title,
    String? note,
    double? servings,
    DateTime? updatedAt,
  }) => MealPlanEntry(
    id: id,
    day: day ?? this.day,
    mealType: mealType ?? this.mealType,
    recipeId: recipeId ?? this.recipeId,
    title: title ?? this.title,
    note: note ?? this.note,
    servings: servings ?? this.servings,
    ownerId: ownerId,
    householdId: householdId,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'day': day,
    'meal_type': mealType,
    'recipe_id': ?recipeId,
    'title': title,
    'note': note,
    'servings': ?servings,
    'owner_id': ?ownerId,
    'household_id': ?householdId,
    'updated_at': _iso(updatedAt),
  };

  factory MealPlanEntry.fromJson(Map<String, dynamic> json) => MealPlanEntry(
    id: json['id'] as String? ?? '',
    day: json['day'] as String? ?? '',
    mealType: json['meal_type'] as String? ?? MealType.dinner,
    recipeId: json['recipe_id'] as String?,
    title: json['title'] as String? ?? '',
    note: json['note'] as String? ?? '',
    servings: (json['servings'] as num?)?.toDouble(),
    ownerId: json['owner_id'] as String?,
    householdId: json['household_id'] as String?,
    updatedAt:
        _date(json['updated_at']) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  );
}

// ------------------------------------------------------- „mám chuť na…“

/// Přání člena rodiny do jídelníčku: recept z kuchařky nebo jen název.
/// Když ho někdo naplánuje, dostane [plannedDay].
class MealWish {
  const MealWish({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.recipeId,
    this.note = '',
    this.authorName = '',
    this.plannedDay,
    this.ownerId,
    this.householdId,
  });

  final String id;
  final String title;
  final String? recipeId;
  final String note;

  /// Jak se autor jmenuje (oslovení v aplikaci, např. „Martinka“).
  final String authorName;

  /// Den ve tvaru [dayKey], na který je jídlo naplánované; null = čeká.
  final String? plannedDay;
  final String? ownerId;
  final String? householdId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isPlanned => plannedDay != null;

  static const _keep = Object();

  /// Zobrazovat: čekající přání a naplánovaná, jejichž den ještě nebyl.
  bool isActive(DateTime today) =>
      plannedDay == null || plannedDay!.compareTo(dayKey(today)) >= 0;

  MealWish copyWith({
    String? title,
    String? note,
    Object? plannedDay = _keep,
    DateTime? updatedAt,
  }) => MealWish(
    id: id,
    title: title ?? this.title,
    recipeId: recipeId,
    note: note ?? this.note,
    authorName: authorName,
    plannedDay: identical(plannedDay, _keep)
        ? this.plannedDay
        : plannedDay as String?,
    ownerId: ownerId,
    householdId: householdId,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'recipe_id': ?recipeId,
    'note': note,
    'author_name': authorName,
    'planned_day': plannedDay,
    'owner_id': ?ownerId,
    'household_id': ?householdId,
    'created_at': _iso(createdAt),
    'updated_at': _iso(updatedAt),
  };

  factory MealWish.fromJson(Map<String, dynamic> json) {
    final updated =
        _date(json['updated_at']) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return MealWish(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      recipeId: json['recipe_id'] as String?,
      note: json['note'] as String? ?? '',
      authorName: json['author_name'] as String? ?? '',
      plannedDay: json['planned_day'] as String?,
      ownerId: json['owner_id'] as String?,
      householdId: json['household_id'] as String?,
      createdAt: _date(json['created_at']) ?? updated,
      updatedAt: updated,
    );
  }
}

// ---------------------------------------------------------- nákupní seznam

/// Kategorie položek nákupního seznamu (hodnoty jako ve sloupci
/// `shopping_items.category`). Prázdná = ještě nezařazeno.
abstract final class ShoppingCategory {
  static const meat = 'maso';
  static const vegetables = 'zelenina';
  static const dairy = 'mlecne';
  static const spices = 'koreni';
  static const other = 'ostatni';

  /// Pořadí na obrazovce.
  static const all = [meat, vegetables, dairy, spices, other];

  static String label(String category) => switch (category) {
    meat => 'Maso a ryby',
    vegetables => 'Zelenina a ovoce',
    dairy => 'Mléčné výrobky a vejce',
    spices => 'Koření',
    _ => 'Ostatní',
  };

  static String normalize(String? value) =>
      all.contains(value) ? value! : other;
}

/// Nákupní seznam (může jich být víc, např. „Kuře na paprice“, „Týden“).
class ShoppingList {
  const ShoppingList({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.ownerId,
    this.householdId,
  });

  final String id;
  final String name;
  final String? ownerId;

  /// Rodina, se kterou je seznam sdílený (`null` = jen můj).
  final String? householdId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get shared => householdId != null;

  static const _keep = Object();

  ShoppingList copyWith({
    String? name,
    Object? householdId = _keep,
    String? ownerId,
    DateTime? updatedAt,
  }) => ShoppingList(
    id: id,
    name: name ?? this.name,
    ownerId: ownerId ?? this.ownerId,
    householdId: identical(householdId, _keep)
        ? this.householdId
        : householdId as String?,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'owner_id': ?ownerId,
    'household_id': householdId,
    'created_at': _iso(createdAt),
    'updated_at': _iso(updatedAt),
  };

  factory ShoppingList.fromJson(Map<String, dynamic> json) {
    final fallback = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return ShoppingList(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Nákupní seznam',
      ownerId: json['owner_id'] as String?,
      householdId: json['household_id'] as String?,
      createdAt: _date(json['created_at']) ?? fallback,
      updatedAt: _date(json['updated_at']) ?? fallback,
    );
  }
}

/// Položka nákupního seznamu.
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.quantity,
    this.unit = '',
    this.checked = false,
    this.sources = const [],
    this.listId,
    this.category = '',
    this.note = '',
    this.photoBase64,
  });

  final String id;

  /// Seznam, do kterého položka patří.
  final String? listId;
  final String name;
  final double? quantity;
  final String unit;

  /// Kategorie ([ShoppingCategory]); prázdná = zařadí se podle názvu.
  final String category;

  /// Upřesnění, např. „podle chuti“, „31 %“.
  final String note;

  /// Malý JPEG produktu. Null = bez fotky, prázdný řetězec = odstraněna.
  final String? photoBase64;

  /// Už je v košíku.
  final bool checked;

  /// Názvy receptů, ze kterých položka pochází (prázdné = přidáno ručně).
  final List<String> sources;
  final DateTime createdAt;
  final DateTime updatedAt;

  static const _keep = Object();

  ShoppingItem copyWith({
    String? name,
    Object? quantity = _keep,
    String? unit,
    bool? checked,
    List<String>? sources,
    String? listId,
    String? category,
    String? note,
    String? photoBase64,
    DateTime? updatedAt,
  }) => ShoppingItem(
    id: id,
    listId: listId ?? this.listId,
    category: category ?? this.category,
    note: note ?? this.note,
    photoBase64: photoBase64 ?? this.photoBase64,
    name: name ?? this.name,
    quantity: identical(quantity, _keep) ? this.quantity : quantity as double?,
    unit: unit ?? this.unit,
    checked: checked ?? this.checked,
    sources: sources ?? this.sources,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'list_id': ?listId,
    'category': category,
    'note': note,
    'photo_base64': ?photoBase64,
    'name': name,
    'quantity': ?quantity,
    'unit': unit,
    'checked': checked,
    'sources': sources,
    'created_at': _iso(createdAt),
    'updated_at': _iso(updatedAt),
  };

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    final fallback = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return ShoppingItem(
      id: json['id'] as String? ?? '',
      listId: json['list_id'] as String?,
      category: json['category'] as String? ?? '',
      note: json['note'] as String? ?? '',
      photoBase64: json['photo_base64'] as String?,
      name: json['name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String? ?? '',
      checked: json['checked'] == true,
      sources: _strings(json['sources']),
      createdAt: _date(json['created_at']) ?? fallback,
      updatedAt: _date(json['updated_at']) ?? fallback,
    );
  }
}
