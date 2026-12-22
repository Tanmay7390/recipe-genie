// Domain model for Recipe Genie.
//
// Mirrors the UML class diagram (Figure 5) of the SRS: User, DietProfile,
// Allergy, RecipeSource (VideoLink / Photo / MoodPrompt), Recipe, Step,
// RecipeIngredient, Ingredient, CookingSession, Place (Shop / Restaurant).

import 'package:flutter/cupertino.dart';

// ───────────────────────────── Allergens ─────────────────────────────

/// The 14 major allergens recognised by UK food law.
enum Allergen {
  peanuts('Peanuts', '🥜'),
  treeNuts('Tree nuts', '🌰'),
  milk('Dairy', '🥛'),
  eggs('Eggs', '🥚'),
  gluten('Gluten', '🌾'),
  soya('Soya', '🫘'),
  fish('Fish', '🐟'),
  crustaceans('Shellfish', '🦐'),
  molluscs('Molluscs', '🦪'),
  sesame('Sesame', '🌱'),
  mustard('Mustard', '🟡'),
  celery('Celery', '🥬'),
  lupin('Lupin', '🌼'),
  sulphites('Sulphites', '🍷');

  const Allergen(this.label, this.emoji);
  final String label;
  final String emoji;
}

enum Severity {
  mild('Mild'),
  moderate('Moderate'),
  severe('Severe');

  const Severity(this.label);
  final String label;

  Color get color => switch (this) {
        Severity.mild => CupertinoColors.systemYellow,
        Severity.moderate => CupertinoColors.systemOrange,
        Severity.severe => CupertinoColors.systemRed,
      };
}

class Allergy {
  const Allergy(this.allergen, this.severity);
  final Allergen allergen;
  final Severity severity;

  Allergy copyWith({Severity? severity}) =>
      Allergy(allergen, severity ?? this.severity);

  Map<String, dynamic> toJson() =>
      {'allergen': allergen.name, 'severity': severity.name};

  factory Allergy.fromJson(Map<String, dynamic> j) => Allergy(
        Allergen.values.byName(j['allergen'] as String),
        Severity.values.byName(j['severity'] as String),
      );
}

// ───────────────────────────── Diet profile ─────────────────────────────

enum DietType {
  none('No preference', '🍽️'),
  vegetarian('Vegetarian', '🥕'),
  vegan('Vegan', '🌱'),
  pescatarian('Pescatarian', '🐟'),
  halal('Halal', '🌙'),
  keto('Low carb', '🥑');

  const DietType(this.label, this.emoji);
  final String label;
  final String emoji;
}

enum MealSlot {
  breakfast('Breakfast', CupertinoIcons.sunrise),
  lunch('Lunch', CupertinoIcons.sun_max),
  dinner('Dinner', CupertinoIcons.moon_stars),
  snack('Snack', CupertinoIcons.circle_grid_hex);

  const MealSlot(this.label, this.icon);
  final String label;
  final IconData icon;

  static MealSlot forTime(DateTime t) {
    if (t.hour < 11) return MealSlot.breakfast;
    if (t.hour < 15) return MealSlot.lunch;
    if (t.hour < 17) return MealSlot.snack;
    return MealSlot.dinner;
  }
}

enum Goal {
  lose('Eat lighter'),
  maintain('Stay balanced'),
  gain('Build muscle');

  const Goal(this.label);
  final String label;
}

/// The user's weekly meal routine: which meals they cook and how long they
/// can spend on a weekday.
class MealRoutine {
  const MealRoutine({
    this.slots = const {MealSlot.breakfast, MealSlot.lunch, MealSlot.dinner},
    this.weekdayMinutes = 30,
    this.goal = Goal.maintain,
  });

  final Set<MealSlot> slots;
  final int weekdayMinutes;
  final Goal goal;

  MealRoutine copyWith({Set<MealSlot>? slots, int? weekdayMinutes, Goal? goal}) =>
      MealRoutine(
        slots: slots ?? this.slots,
        weekdayMinutes: weekdayMinutes ?? this.weekdayMinutes,
        goal: goal ?? this.goal,
      );

  Map<String, dynamic> toJson() => {
        'slots': slots.map((s) => s.name).toList(),
        'weekdayMinutes': weekdayMinutes,
        'goal': goal.name,
      };

  factory MealRoutine.fromJson(Map<String, dynamic> j) => MealRoutine(
        slots: (j['slots'] as List).map((s) => MealSlot.values.byName(s as String)).toSet(),
        weekdayMinutes: j['weekdayMinutes'] as int,
        goal: Goal.values.byName(j['goal'] as String),
      );
}

class DietProfile {
  const DietProfile({
    this.dietType = DietType.none,
    this.dailyCalorieGoal = 2000,
    this.allergies = const [],
    this.routine = const MealRoutine(),
  });

  final DietType dietType;
  final int dailyCalorieGoal;
  final List<Allergy> allergies;
  final MealRoutine routine;

  Severity? severityOf(Allergen a) {
    for (final x in allergies) {
      if (x.allergen == a) return x.severity;
    }
    return null;
  }

  DietProfile copyWith({
    DietType? dietType,
    int? dailyCalorieGoal,
    List<Allergy>? allergies,
    MealRoutine? routine,
  }) =>
      DietProfile(
        dietType: dietType ?? this.dietType,
        dailyCalorieGoal: dailyCalorieGoal ?? this.dailyCalorieGoal,
        allergies: allergies ?? this.allergies,
        routine: routine ?? this.routine,
      );

  Map<String, dynamic> toJson() => {
        'dietType': dietType.name,
        'dailyCalorieGoal': dailyCalorieGoal,
        'allergies': allergies.map((a) => a.toJson()).toList(),
        'routine': routine.toJson(),
      };

  factory DietProfile.fromJson(Map<String, dynamic> j) => DietProfile(
        dietType: DietType.values.byName(j['dietType'] as String),
        dailyCalorieGoal: j['dailyCalorieGoal'] as int,
        allergies: (j['allergies'] as List)
            .map((a) => Allergy.fromJson(Map<String, dynamic>.from(a as Map)))
            .toList(),
        routine: MealRoutine.fromJson(Map<String, dynamic>.from(j['routine'] as Map)),
      );
}

class UserAccount {
  const UserAccount({required this.id, required this.name, required this.email});
  final String id;
  final String name;
  final String email;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}

// ───────────────────────────── Recipe source ─────────────────────────────

enum SourcePlatform {
  tiktok('TikTok', CupertinoIcons.music_note_2),
  instagram('Instagram', CupertinoIcons.camera_circle),
  youtube('YouTube', CupertinoIcons.play_rectangle_fill);

  const SourcePlatform(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum SourceKind { video, photo, mood }

enum InputMode { chat, voice }

/// Where a recipe came from. The original link and creator are always kept
/// so the recipe card can credit them (F2.3, BR2, NF5). Videos are never
/// downloaded or re-hosted — only the link and public thumbnail are kept.
class RecipeSource {
  const RecipeSource({
    required this.kind,
    this.platform,
    this.url,
    this.creator,
    this.caption,
    this.thumbnailUrl,
    this.photoUrl,
    this.prompt,
    this.inputMode = InputMode.chat,
  });

  final SourceKind kind;
  final SourcePlatform? platform;
  final String? url;
  final String? creator;
  final String? caption;
  final String? thumbnailUrl;
  final String? photoUrl;
  final String? prompt;
  final InputMode inputMode;

  RecipeSource copyWith({String? photoUrl}) => RecipeSource(
        kind: kind,
        platform: platform,
        url: url,
        creator: creator,
        caption: caption,
        thumbnailUrl: thumbnailUrl,
        photoUrl: photoUrl ?? this.photoUrl,
        prompt: prompt,
        inputMode: inputMode,
      );

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'platform': platform?.name,
        'url': url,
        'creator': creator,
        'caption': caption,
        'thumbnailUrl': thumbnailUrl,
        'photoUrl': photoUrl,
        'prompt': prompt,
        'inputMode': inputMode.name,
      };

  factory RecipeSource.fromJson(Map<String, dynamic> j) => RecipeSource(
        kind: SourceKind.values.asNameMap()[j['kind']] ?? SourceKind.mood,
        platform: SourcePlatform.values.asNameMap()[j['platform']],
        url: j['url'] as String?,
        creator: j['creator'] as String?,
        caption: j['caption'] as String?,
        thumbnailUrl: j['thumbnailUrl'] as String?,
        photoUrl: j['photoUrl'] as String?,
        prompt: j['prompt'] as String?,
        inputMode: InputMode.values.asNameMap()[j['inputMode']] ?? InputMode.chat,
      );
}

// ───────────────────────────── Recipe ─────────────────────────────

/// Supermarket categories, used to match missing ingredients to shops.
const ingredientCategories = [
  'Produce', 'Dairy', 'Meat & fish', 'Bakery', 'Pantry', 'Spices',
  'Frozen', 'World foods', 'Free-from', 'Drinks', 'Other',
];

class Ingredient {
  const Ingredient({
    required this.id,
    required this.name,
    this.allergens = const {},
    this.category = 'Other',
  });

  final String id;
  final String name;
  final Set<Allergen> allergens;
  final String category;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'allergens': allergens.map((a) => a.name).toList(),
        'category': category,
      };

  factory Ingredient.fromJson(Map<String, dynamic> j) => Ingredient(
        id: j['id'] as String,
        name: j['name'] as String,
        allergens: {
          for (final a in (j['allergens'] as List? ?? const []))
            if (Allergen.values.asNameMap()[a] != null) Allergen.values.asNameMap()[a]!,
        },
        category: (j['category'] as String?) ?? 'Other',
      );
}

/// Association class between Recipe and Ingredient (quantity + unit).
class RecipeIngredient {
  const RecipeIngredient(this.ingredient, this.quantity, this.unit, {this.note});

  final Ingredient ingredient;
  final double quantity;
  final String unit;
  final String? note;

  RecipeIngredient scaled(double factor) =>
      RecipeIngredient(ingredient, quantity * factor, unit, note: note);

  RecipeIngredient withIngredient(Ingredient i) =>
      RecipeIngredient(i, quantity, unit, note: note);

  String get amountLabel {
    if (quantity <= 0) return unit;
    final q = formatQuantity(quantity);
    if (unit.isEmpty) return q;
    return '$q $unit';
  }

  Map<String, dynamic> toJson() => {
        'ingredient': ingredient.toJson(),
        'quantity': quantity,
        'unit': unit,
        'note': note,
      };

  factory RecipeIngredient.fromJson(Map<String, dynamic> j) => RecipeIngredient(
        Ingredient.fromJson(Map<String, dynamic>.from(j['ingredient'] as Map)),
        (j['quantity'] as num?)?.toDouble() ?? 0,
        (j['unit'] as String?) ?? '',
        note: j['note'] as String?,
      );
}

String formatQuantity(double q) {
  if (q >= 10) return q.round().toString();
  final whole = q.floor();
  final frac = q - whole;
  const fractions = [(0.25, '¼'), (0.33, '⅓'), (0.5, '½'), (0.67, '⅔'), (0.75, '¾')];
  for (final (value, glyph) in fractions) {
    if ((frac - value).abs() < 0.06) {
      return whole == 0 ? glyph : '$whole$glyph';
    }
  }
  if (frac < 0.06) return whole.toString();
  if (frac > 0.94) return (whole + 1).toString();
  return q.toStringAsFixed(1);
}

enum StepKind {
  prep(CupertinoIcons.scissors),
  boil(CupertinoIcons.drop),
  cook(CupertinoIcons.flame),
  bake(CupertinoIcons.thermometer),
  mix(CupertinoIcons.hand_raised),
  rest(CupertinoIcons.timer),
  assemble(CupertinoIcons.square_stack_3d_up),
  season(CupertinoIcons.circle_grid_3x3),
  serve(CupertinoIcons.sparkles);

  const StepKind(this.icon);
  final IconData icon;
}

class RecipeStep {
  const RecipeStep({
    required this.instruction,
    this.durationSec = 0,
    this.tip,
    this.kind = StepKind.cook,
    this.videoTimestampSec,
    this.imageUrl,
  });

  final String instruction;

  /// Estimated time for the step; 0 means the step has no timer.
  final int durationSec;
  final String? tip;
  final StepKind kind;

  /// Where this step happens in the original video (YouTube), so the user
  /// can watch that moment as the step's clip (F5.1) without re-hosting.
  final int? videoTimestampSec;
  final String? imageUrl;

  bool get hasTimer => durationSec > 0;
  IconData get icon => kind.icon;

  RecipeStep withInstruction(String text) => RecipeStep(
        instruction: text,
        durationSec: durationSec,
        tip: tip,
        kind: kind,
        videoTimestampSec: videoTimestampSec,
        imageUrl: imageUrl,
      );

  Map<String, dynamic> toJson() => {
        'instruction': instruction,
        'durationSec': durationSec,
        'tip': tip,
        'kind': kind.name,
        'videoTimestampSec': videoTimestampSec,
        'imageUrl': imageUrl,
      };

  factory RecipeStep.fromJson(Map<String, dynamic> j) => RecipeStep(
        instruction: j['instruction'] as String,
        durationSec: (j['durationSec'] as num?)?.toInt() ?? 0,
        tip: j['tip'] as String?,
        kind: StepKind.values.asNameMap()[j['kind']] ?? StepKind.cook,
        videoTimestampSec: (j['videoTimestampSec'] as num?)?.toInt(),
        imageUrl: j['imageUrl'] as String?,
      );
}

enum Difficulty {
  easy('Easy'),
  medium('Medium'),
  hard('Hard');

  const Difficulty(this.label);
  final String label;
}

class Nutrition {
  const Nutrition({required this.calories, required this.protein, required this.carbs, required this.fat});
  final int calories;
  final int protein;
  final int carbs;
  final int fat;

  Map<String, dynamic> toJson() => {'calories': calories, 'protein': protein, 'carbs': carbs, 'fat': fat};
  factory Nutrition.fromJson(Map<String, dynamic> j) => Nutrition(
        calories: (j['calories'] as num?)?.toInt() ?? 0,
        protein: (j['protein'] as num?)?.toInt() ?? 0,
        carbs: (j['carbs'] as num?)?.toInt() ?? 0,
        fat: (j['fat'] as num?)?.toInt() ?? 0,
      );
}

class SafeSwap {
  const SafeSwap({required this.replacement, required this.why});
  final Ingredient replacement;
  final String why;

  Map<String, dynamic> toJson() => {'replacement': replacement.toJson(), 'why': why};
  factory SafeSwap.fromJson(Map<String, dynamic> j) => SafeSwap(
        replacement: Ingredient.fromJson(Map<String, dynamic>.from(j['replacement'] as Map)),
        why: (j['why'] as String?) ?? '',
      );
}

class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.servings,
    required this.totalMinutes,
    required this.nutrition,
    required this.difficulty,
    required this.costPerServing,
    required this.cuisine,
    required this.ingredients,
    required this.steps,
    required this.source,
    required this.createdAt,
    this.imageUrl,
    this.tools = const [],
    this.tags = const {},
    this.diets = const {},
    this.swaps = const {},
  });

  final String id;
  final String title;
  final String subtitle;
  final String emoji;

  /// Network URL (video thumbnail, uploaded photo, generated image) or null,
  /// in which case the UI renders the dish's emoji artwork.
  final String? imageUrl;
  final int servings;
  final int totalMinutes;

  /// Per serving. Always shown as an estimate (NF5).
  final Nutrition nutrition;
  final Difficulty difficulty;
  final double costPerServing;
  final String cuisine;
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;
  final List<String> tools;
  final Set<String> tags;

  /// Diet types this dish fits (DietType.none always fits).
  final Set<DietType> diets;

  /// AI-suggested safe swaps keyed by ingredient id (validated by the
  /// allergy guard before they are shown).
  final Map<String, List<SafeSwap>> swaps;
  final RecipeSource source;
  final DateTime createdAt;

  bool fitsDiet(DietType d) => d == DietType.none || diets.contains(d);

  Set<Allergen> get allergens => {for (final i in ingredients) ...i.ingredient.allergens};

  Recipe copyWith({
    String? id,
    String? title,
    String? imageUrl,
    List<RecipeIngredient>? ingredients,
    List<RecipeStep>? steps,
    RecipeSource? source,
  }) =>
      Recipe(
        id: id ?? this.id,
        title: title ?? this.title,
        subtitle: subtitle,
        emoji: emoji,
        imageUrl: imageUrl ?? this.imageUrl,
        servings: servings,
        totalMinutes: totalMinutes,
        nutrition: nutrition,
        difficulty: difficulty,
        costPerServing: costPerServing,
        cuisine: cuisine,
        ingredients: ingredients ?? this.ingredients,
        steps: steps ?? this.steps,
        tools: tools,
        tags: tags,
        diets: diets,
        swaps: swaps,
        source: source ?? this.source,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'emoji': emoji,
        'imageUrl': imageUrl,
        'servings': servings,
        'totalMinutes': totalMinutes,
        'nutrition': nutrition.toJson(),
        'difficulty': difficulty.name,
        'costPerServing': costPerServing,
        'cuisine': cuisine,
        'ingredients': ingredients.map((i) => i.toJson()).toList(),
        'steps': steps.map((s) => s.toJson()).toList(),
        'tools': tools,
        'tags': tags.toList(),
        'diets': diets.map((d) => d.name).toList(),
        'swaps': swaps.map((k, v) => MapEntry(k, v.map((s) => s.toJson()).toList())),
        'source': source.toJson(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory Recipe.fromJson(Map<String, dynamic> j) => Recipe(
        id: j['id'] as String,
        title: j['title'] as String,
        subtitle: (j['subtitle'] as String?) ?? '',
        emoji: (j['emoji'] as String?) ?? '🍽️',
        imageUrl: j['imageUrl'] as String?,
        servings: (j['servings'] as num?)?.toInt() ?? 2,
        totalMinutes: (j['totalMinutes'] as num?)?.toInt() ?? 30,
        nutrition: Nutrition.fromJson(Map<String, dynamic>.from((j['nutrition'] as Map?) ?? const {})),
        difficulty: Difficulty.values.asNameMap()[j['difficulty']] ?? Difficulty.easy,
        costPerServing: (j['costPerServing'] as num?)?.toDouble() ?? 0,
        cuisine: (j['cuisine'] as String?) ?? '',
        ingredients: [
          for (final i in (j['ingredients'] as List? ?? const []))
            RecipeIngredient.fromJson(Map<String, dynamic>.from(i as Map)),
        ],
        steps: [
          for (final s in (j['steps'] as List? ?? const [])) RecipeStep.fromJson(Map<String, dynamic>.from(s as Map)),
        ],
        tools: List<String>.from(j['tools'] as List? ?? const []),
        tags: Set<String>.from(j['tags'] as List? ?? const []),
        diets: {
          for (final d in (j['diets'] as List? ?? const []))
            if (DietType.values.asNameMap()[d] != null) DietType.values.asNameMap()[d]!,
        },
        swaps: {
          for (final e in Map<String, dynamic>.from((j['swaps'] as Map?) ?? const {}).entries)
            e.key: [for (final s in e.value as List) SafeSwap.fromJson(Map<String, dynamic>.from(s as Map))],
        },
        source: RecipeSource.fromJson(Map<String, dynamic>.from(j['source'] as Map)),
        createdAt: DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
      );
}

/// A lightweight dish idea returned for a mood prompt (F3.3). The full
/// recipe is written only when the user picks one — this keeps mood
/// suggestions inside the 5-second target (NF1).
class MoodIdea {
  const MoodIdea({
    required this.title,
    required this.description,
    required this.emoji,
    required this.minutes,
    required this.calories,
    required this.cuisine,
    required this.why,
    required this.diets,
    required this.mainIngredients,
  });

  final String title;
  final String description;
  final String emoji;
  final int minutes;
  final int calories;
  final String cuisine;
  final String why;
  final Set<DietType> diets;
  final List<String> mainIngredients;

  factory MoodIdea.fromJson(Map<String, dynamic> j) => MoodIdea(
        title: j['title'] as String,
        description: (j['description'] as String?) ?? '',
        emoji: (j['emoji'] as String?) ?? '🍽️',
        minutes: (j['minutes'] as num?)?.toInt() ?? 30,
        calories: (j['calories'] as num?)?.toInt() ?? 0,
        cuisine: (j['cuisine'] as String?) ?? '',
        why: (j['why'] as String?) ?? '',
        diets: {
          for (final d in (j['diets'] as List? ?? const []))
            if (DietType.values.asNameMap()[d] != null) DietType.values.asNameMap()[d]!,
        },
        mainIngredients: List<String>.from(j['mainIngredients'] as List? ?? const []),
      );
}

// ───────────────────────────── Allergy guard output ─────────────────────────────

class AllergyWarning {
  const AllergyWarning({
    required this.item,
    required this.allergen,
    required this.severity,
    required this.swaps,
  });

  final RecipeIngredient item;
  final Allergen allergen;
  final Severity severity;
  final List<SafeSwap> swaps;
}

// ───────────────────────────── Library & log ─────────────────────────────

/// A recipe stored in the user's Firestore library. `saved` separates the
/// library from recent history; both live in users/{uid}/recipes.
class RecipeRecord {
  const RecipeRecord({
    required this.recipe,
    required this.saved,
    required this.lastOpenedAt,
    this.savedAt,
    this.rating = 0,
    this.timesCooked = 0,
  });

  final Recipe recipe;
  final bool saved;
  final DateTime? savedAt;
  final DateTime lastOpenedAt;
  final int rating;
  final int timesCooked;
}

class MealLogEntry {
  const MealLogEntry({
    required this.id,
    required this.title,
    required this.calories,
    required this.at,
    required this.slot,
    required this.emoji,
    this.imageUrl,
    this.recipeId,
  });

  final String id;
  final String title;
  final int calories;
  final DateTime at;
  final MealSlot slot;
  final String emoji;
  final String? imageUrl;
  final String? recipeId;
}

// ───────────────────────────── Places ─────────────────────────────

enum PlaceKind { shop, restaurant }

/// A place returned by Gemini grounded on Google Maps. [mapsUri] is the
/// Google Maps source, which must be shown with the result.
class Place {
  const Place({
    required this.name,
    required this.kind,
    required this.address,
    this.distanceKm,
    this.openingHours,
    this.openNow,
    this.cuisine,
    this.rating,
    this.priceLevel,
    this.stocks = const [],
    this.servesDish = false,
    this.note,
    this.mapsUri,
    this.placeId,
  });

  final String name;
  final PlaceKind kind;
  final String address;
  final double? distanceKm;
  final String? openingHours;
  final bool? openNow;
  final String? cuisine;
  final double? rating;
  final int? priceLevel;
  final List<String> stocks;
  final bool servesDish;
  final String? note;
  final String? mapsUri;
  final String? placeId;

  int? get walkMinutes => distanceKm == null ? null : (distanceKm! / 0.08).round().clamp(1, 999);

  Place withSource({String? mapsUri, String? placeId}) => Place(
        name: name,
        kind: kind,
        address: address,
        distanceKm: distanceKm,
        openingHours: openingHours,
        openNow: openNow,
        cuisine: cuisine,
        rating: rating,
        priceLevel: priceLevel,
        stocks: stocks,
        servesDish: servesDish,
        note: note,
        mapsUri: mapsUri ?? this.mapsUri,
        placeId: placeId ?? this.placeId,
      );
}
