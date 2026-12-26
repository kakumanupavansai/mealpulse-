import '../../models/models.dart';

/// Kinds of dishes that are alternatives to each other on a plate.
///
/// A mess menu offers far more than one person eats: two flatbreads, three
/// rice dishes, tea and coffee and milk. One dish per kind is counted.
enum _Kind {
  // Starches share the plate, see [NutritionEstimator._starchShare].
  bread, rice, tiffin, cereal,
  main, dal, dryCurry, egg, curd, salad, crisp, chutney, snack, sweet, fruit,
  drink;

  bool get isStarch => index <= cereal.index;
}

class _Dish {
  final RegExp pattern;
  final _Kind kind;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  _Dish(String keywords, this.kind, this.calories, this.protein, this.carbs,
      this.fat)
      : pattern = RegExp('\\b(?:$keywords)', caseSensitive: false);
}

/// Estimates nutrition from the dishes on the menu.
///
/// Values are approximate figures for one typical hostel serving. They are
/// meant for comparing meals, not for medical or dietary use.
abstract final class NutritionEstimator {
  /// First match wins, so specific dishes come before general ones.
  static final List<_Dish> _dishes = [
    // ── Rice with meat or paneer ────────────────────────────────────────────
    _Dish('(?:chicken|mutton|fish|prawn|egg).*(?:biryani|pulao|pulav|fried rice)',
        _Kind.rice, 450, 24, 52, 16),
    _Dish('paneer.*(?:biryani|pulao|pulav|fried rice)', _Kind.rice, 420, 14, 54, 16),

    // ── Tiffin and stuffed breads ───────────────────────────────────────────
    _Dish('paneer.*(?:paratha|dosa|naan)', _Kind.tiffin, 340, 12, 40, 14),
    _Dish('(?:aloo|gobi|gobhi|methi|mooli).*paratha', _Kind.tiffin, 300, 7, 44, 11),
    _Dish('pav bhaji', _Kind.tiffin, 380, 10, 55, 14),
    _Dish('vada pav', _Kind.snack, 290, 7, 42, 11),
    _Dish('dahi (?:vada|bhalla)', _Kind.curd, 150, 6, 17, 6),
    _Dish('(?:cho?le )?(?:bhature|bhatura)', _Kind.tiffin, 400, 9, 54, 17),
    _Dish('(?:poori|(?<!dahi |pani |bhel )puri)\\b', _Kind.tiffin, 320, 6, 40, 15),
    _Dish('masala dosa', _Kind.tiffin, 330, 7, 50, 11),
    _Dish('(?:dosa|utt?app?am|pesarattu)', _Kind.tiffin, 270, 7, 42, 8),
    _Dish('(?:idly|idli)', _Kind.tiffin, 180, 6, 37, 1),
    _Dish('(?:medu vada|\\bvada\\b|bonda|punugulu(?! curry)|bajji|pakod|pakor)', _Kind.tiffin, 280, 8, 32, 13),
    _Dish('(?:upma|poha|uggani|sevai|shavige|vermicelli|daliya|dalia|kh?itchidi|khichdi|kitchidi|pongal)',
        _Kind.tiffin, 260, 7, 42, 7),
    _Dish('(?:tepla|thepla)', _Kind.tiffin, 220, 6, 32, 8),

    // ── Egg, meat, fish and paneer ──────────────────────────────────────────
    _Dish('(?:double egg|egg.*(?:curry|masala))', _Kind.main, 260, 15, 8, 18),
    _Dish('boiled egg', _Kind.egg, 78, 6, 1, 5),
    _Dish('(?:omlet|omelet|scrambled egg|egg bhurji|egg)', _Kind.egg, 170, 12, 3, 12),
    _Dish('chicken.*(?:fry|varuval|tikka(?! masala))', _Kind.main, 270, 32, 6, 13),
    _Dish('chicken', _Kind.main, 300, 29, 9, 16),
    _Dish('(?:mutton|lamb|meat|keema)', _Kind.main, 330, 26, 8, 21),
    _Dish('(?:fish|prawn)', _Kind.main, 230, 25, 7, 11),
    _Dish('paneer', _Kind.main, 250, 12, 10, 18),

    // ── Rice and noodles ────────────────────────────────────────────────────
    _Dish('(?:biryani|pulao|pulav)', _Kind.rice, 320, 7, 54, 8),
    _Dish('(?:noodles|pasta|macroni|macaroni|maggi)', _Kind.rice, 260, 7, 42, 7),
    _Dish('(?:fried rice|ghee rice|bisbele|bisi bele|bhagara|pulihora|(?:lemon|tomato|pudina|jeera|curd|tamarind|coconut) rice)',
        _Kind.rice, 270, 5, 47, 7),
    _Dish('\\brice\\b', _Kind.rice, 200, 4, 44, 0.5),

    // ── Sweets and desserts ─────────────────────────────────────────────────
    _Dish('(?:gulab jamun|jilebi|jalebi|laddu|ladoo|halwa|kalakand|peda|rasa ?malai|double ka me|pooranam|barfi|cake)',
        _Kind.sweet, 180, 3, 28, 7),
    _Dish('(?:kheer|payasam|custard|ice cream)', _Kind.sweet, 160, 4, 25, 5),

    // ── Snacks ──────────────────────────────────────────────────────────────
    _Dish('samosa', _Kind.snack, 250, 5, 28, 13),
    _Dish('(?:bhel ?puri|dahi puri|pani puri|papdi|chaa?t\\b|ragda)', _Kind.snack, 220, 6, 34, 7),
    _Dish('manchuria', _Kind.snack, 200, 5, 22, 10),
    _Dish('(?:chips|fryums|papad|boondi|appalam)', _Kind.crisp, 70, 1, 8, 4),
    _Dish('(?:sprouts|sundal|(?:chana|chick ?peas?|beans?|soya bean|chaa?t) salad)', _Kind.salad, 100, 6, 16, 1.5),
    _Dish('(?:corn salad|sweet potato|russian salad|yogurt salad)', _Kind.salad, 120, 3, 20, 3),
    _Dish('(?:salad|onions?\\b|tomato and onions)', _Kind.salad, 30, 1, 6, 0.2),

    // ── Curd, chutneys and pickles ──────────────────────────────────────────
    _Dish('(?:chutney|pickle|sauce|podi|(?<!butter ?\\+ ?)jam\\b)', _Kind.chutney, 45, 1, 4, 3),
    _Dish('raith?a', _Kind.curd, 60, 3, 6, 3),
    _Dish('\\b(?:curd|yogurt)\\b', _Kind.curd, 65, 3.5, 5, 3.5),

    // ── Drinks ──────────────────────────────────────────────────────────────
    _Dish('(?:milk ?shake|lassi|badam milk)', _Kind.drink, 160, 5, 23, 5),
    _Dish('(?:butter ?milk|majjiga(?! pulusu)|lemon water|jal ?jeera)', _Kind.drink, 35, 1, 5, 1),
    _Dish('(?:malt|juice)', _Kind.drink, 100, 2, 22, 0.8),
    _Dish('\\b(?:tea|coff?ee|milk)\\b', _Kind.drink, 80, 3, 11, 3),

    // ── Breads and cereals ──────────────────────────────────────────────────
    _Dish('peanut butter', _Kind.cereal, 260, 8, 34, 11),
    _Dish('bread', _Kind.cereal, 210, 5, 32, 7),
    _Dish('(?:chocos|corn ?flakes|mue?sli|museli|oats)', _Kind.cereal, 180, 6, 33, 3),
    _Dish('(?:naan|paratha|kulcha)', _Kind.bread, 260, 6, 38, 9),
    _Dish('(?:roti|pulka|phulka|chapath?i)', _Kind.bread, 180, 6, 34, 2.5),

    // ── Soups, rasam and sambar ─────────────────────────────────────────────
    _Dish('(?:sambar|pulusu)', _Kind.dal, 80, 3, 12, 2),
    _Dish('(?:rasam|charu|soup)', _Kind.dal, 50, 1.5, 8, 1.5),

    // ── Dals and curries ────────────────────────────────────────────────────
    _Dish('(?:rajma|chana|channa|chole|chick ?peas?|lobia|soya|beans curry|kidney|punugulu curry)', _Kind.main, 170, 8, 24, 5),
    _Dish('(?:\\bdal\\b|pappu|dhal)', _Kind.dal, 110, 6, 15, 3),
    _Dish('(?:poriyal|stir fry|boiled fry)', _Kind.dryCurry, 80, 2, 9, 4),
    _Dish('\\bfry\\b', _Kind.dryCurry, 110, 2, 12, 6),
    _Dish('(?:curry|masala|kurma|korma|salan|jalfrezi|mushroom|gravy|kofta|baby corn)', _Kind.main, 130, 3, 14, 7),

    // ── Fruit ───────────────────────────────────────────────────────────────
    _Dish('(?:fruit|banana|apple|pine ?apple|pomegranate|grapes|melon|papaya|orange|guava)', _Kind.fruit, 60, 0.7, 15, 0.2),
  ];

  static _Dish? _match(String name) {
    // "Cup Cake (Egg Less)" contains no egg.
    final cleaned = name.replaceAll(
        RegExp(r'\(?\begg[\s-]*(?:less|free)\)?', caseSensitive: false), '');
    for (final dish in _dishes) {
      if (dish.pattern.hasMatch(cleaned)) return dish;
    }
    return null;
  }

  /// Dishes that somebody with [preference] would eat from [items].
  ///
  /// Veg dishes are common to everyone and Non-Veg adds the non-veg ones.
  /// Special keeps every dish, because a Special mess also serves the eggs and
  /// chicken.
  static List<FoodItem> itemsFor(List<FoodItem> items, String preference) =>
      items
          .where((i) =>
              preference == 'Special' ||
              i.category == 'Veg' ||
              i.category == preference)
          .toList();

  /// How much of a full serving of each starch fits on one plate. Somebody
  /// who takes both roti and rice takes less of each.
  static double _starchShare(int starches) => switch (starches) {
        <= 1 => 1,
        2 => 0.6,
        _ => 0.45,
      };

  /// Estimated nutrition of a typical plate, or null when no dish is known.
  static NutritionInfo? estimate(List<FoodItem> items, String preference) {
    final plate = <_Kind, _Dish>{};
    var mainIsPreferred = false;

    for (final item in itemsFor(items, preference)) {
      final dish = _match(item.name);
      if (dish == null) continue;
      final current = plate[dish.kind];

      if (dish.kind == _Kind.main) {
        // The main dish comes from the preferred category when it has one: a
        // Non-Veg plate gets the chicken, not the paneer.
        final isPreferred = item.category == preference;
        if (mainIsPreferred && !isPreferred) continue;
        if (isPreferred && !mainIsPreferred) {
          mainIsPreferred = true;
          plate[dish.kind] = dish;
          continue;
        }
      }
      if (current == null || dish.calories > current.calories) {
        plate[dish.kind] = dish;
      }
    }
    if (plate.isEmpty) return null;

    final share = _starchShare(plate.keys.where((k) => k.isStarch).length);
    double sum(double Function(_Dish) field) => plate.values.fold<double>(
        0, (total, d) => total + field(d) * (d.kind.isStarch ? share : 1));

    return NutritionInfo(
      id: 'estimate',
      servingSize: '1 plate',
      calories: sum((d) => d.calories),
      proteinGrams: sum((d) => d.protein),
      carbsGrams: sum((d) => d.carbs),
      fatGrams: sum((d) => d.fat),
    );
  }

  /// Sum of the estimates of all [meals], or null when nothing is known.
  static NutritionInfo? estimateDay(List<Meal> meals, String preference) {
    final estimates = meals
        .map((m) => estimate(m.items, preference))
        .whereType<NutritionInfo>()
        .toList();
    if (estimates.isEmpty) return null;
    double sum(double? Function(NutritionInfo) field) =>
        estimates.fold<double>(0, (total, n) => total + (field(n) ?? 0));
    return NutritionInfo(
      id: 'estimate-day',
      servingSize: '1 day',
      calories: sum((n) => n.calories),
      proteinGrams: sum((n) => n.proteinGrams),
      carbsGrams: sum((n) => n.carbsGrams),
      fatGrams: sum((n) => n.fatGrams),
    );
  }

  /// Whether the estimator knows [name]. Used to check coverage in tests.
  static bool knows(String name) => _match(name) != null;
}
