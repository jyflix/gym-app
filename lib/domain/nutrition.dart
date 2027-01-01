import 'json.dart';

enum MealSlot {
  breakfast('Breakfast'),
  lunch('Lunch'),
  snack('Snacks'),
  dinner('Dinner');

  const MealSlot(this.label);

  final String label;
}

/// Energy and macronutrients. Grams, except [kcal].
class const Macros({
  final double kcal = 0,
  final double protein = 0,
  final double carbs = 0,
  final double fat = 0,
}) {
  Macros operator +(Macros o) => Macros(
    kcal: kcal + o.kcal,
    protein: protein + o.protein,
    carbs: carbs + o.carbs,
    fat: fat + o.fat,
  );

  Macros operator *(double n) => Macros(
    kcal: kcal * n,
    protein: protein * n,
    carbs: carbs * n,
    fat: fat * n,
  );
}

enum FoodTag { vegan, vegetarian, egg, meat, fish, drink, quick }

/// An entry in the food library. The library ships with the app.
class const Food({
  required final String id,
  required final String name,
  required final String serving,
  required final Macros macros,
  final List<FoodTag> tags = const [],
}) {
  bool get isVegan => tags.contains(FoodTag.vegan);
  bool get isVegetarian => isVegan || tags.contains(FoodTag.vegetarian);
}

/// Something a member ate.
class const MealEntry({
  required final String id,
  required final String memberId,
  required final DateTime at,
  required final MealSlot slot,
  required final String foodId,

  /// Servings.
  final double qty = 1,

  /// When it was written down, which can be days after [at].
  final DateTime? logged,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        memberId: j['memberId'] as String,
        at: dateIn(j['at']),
        slot: enumIn(MealSlot.values, j['slot'], MealSlot.snack),
        foodId: j['foodId'] as String,
        qty: (j['qty'] as num? ?? 1).toDouble(),
        logged: dateInOrNull(j['logged']),
      );

  DateTime get written => logged ?? at;

  MealEntry copyWith({double? qty}) => MealEntry(
    id: id,
    memberId: memberId,
    at: at,
    slot: slot,
    foodId: foodId,
    qty: qty ?? this.qty,
    logged: logged,
  );

  Json toJson() => {
    'id': id,
    'memberId': memberId,
    'at': dateOut(at),
    'slot': slot.name,
    'foodId': foodId,
    'qty': qty,
    if (logged != null) 'logged': dateOut(logged!),
  };
}

class const PlannedMeal({
  required final MealSlot slot,
  required final String title,
  final String detail = '',
}) {
  new fromJson(Json j)
    : this(
        slot: enumIn(MealSlot.values, j['slot'], MealSlot.snack),
        title: j['title'] as String,
        detail: j['detail'] as String? ?? '',
      );

  Json toJson() => {'slot': slot.name, 'title': title, 'detail': detail};

  PlannedMeal copyWith({MealSlot? slot, String? title, String? detail}) =>
      PlannedMeal(
        slot: slot ?? this.slot,
        title: title ?? this.title,
        detail: detail ?? this.detail,
      );
}

/// Daily targets and meal ideas for one member. Keyed by the member.
class const DietPlan({
  required final String memberId,

  /// Null when the app worked it out from the member's goal.
  final String? authorId,
  required final Macros target,
  final int waterMl = 2500,
  final List<PlannedMeal> meals = const [],
  final String note = '',
  required final DateTime updated,
}) {
  new fromJson(Json j)
    : this(
        memberId: j['memberId'] as String,
        authorId: j['authorId'] as String?,
        target: Macros(
          kcal: (j['kcal'] as num).toDouble(),
          protein: (j['protein'] as num).toDouble(),
          carbs: (j['carbs'] as num).toDouble(),
          fat: (j['fat'] as num).toDouble(),
        ),
        waterMl: j['waterMl'] as int? ?? 2500,
        meals: listIn(j['meals'], PlannedMeal.fromJson),
        note: j['note'] as String? ?? '',
        updated: dateIn(j['updated']),
      );

  Json toJson() => {
    'memberId': memberId,
    'authorId': ?authorId,
    'kcal': target.kcal,
    'protein': target.protein,
    'carbs': target.carbs,
    'fat': target.fat,
    'waterMl': waterMl,
    'meals': [for (final m in meals) m.toJson()],
    'note': note,
    'updated': dateOut(updated),
  };

  DietPlan copyWith({
    String? authorId,
    Macros? target,
    int? waterMl,
    List<PlannedMeal>? meals,
    String? note,
    DateTime? updated,
  }) => DietPlan(
    memberId: memberId,
    authorId: authorId ?? this.authorId,
    target: target ?? this.target,
    waterMl: waterMl ?? this.waterMl,
    meals: meals ?? this.meals,
    note: note ?? this.note,
    updated: updated ?? this.updated,
  );
}

/// Feedback from the nutritionist on a member's food log.
class const DietNote({
  required final String id,
  required final String memberId,
  required final String by,
  required final DateTime at,
  required final String text,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        memberId: j['memberId'] as String,
        by: j['by'] as String,
        at: dateIn(j['at']),
        text: j['text'] as String,
      );

  Json toJson() => {
    'id': id,
    'memberId': memberId,
    'by': by,
    'at': dateOut(at),
    'text': text,
  };
}
