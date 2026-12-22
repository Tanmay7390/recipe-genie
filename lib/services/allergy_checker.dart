// AllergyChecker service (F4).
//
// Safety does not rely on the AI alone: every ingredient is checked against
// (a) the allergens the model declared and (b) a deterministic keyword scan
// for the UK's 14 major allergens. Any swap — whether suggested by the model
// or by the built-in substitution table — is re-scanned and only offered if
// it is free of every allergen the user has saved (NF2).

import '../models/models.dart';

class AllergenLexicon {
  static const Map<Allergen, List<String>> _keywords = {
    Allergen.milk: [
      'milk', 'cream', 'butter', 'buttermilk', 'cheese', 'parmesan', 'parmigiano', 'pecorino', 'mozzarella',
      'cheddar', 'feta', 'halloumi', 'ricotta', 'mascarpone', 'paneer', 'ghee', 'yogurt', 'yoghurt', 'curd',
      'whey', 'casein', 'creme fraiche', 'crème fraîche', 'custard', 'lactose', 'burrata', 'gruyere', 'brie',
      'labneh', 'kefir', 'queso', 'gouda', 'camembert', 'skyr',
    ],
    Allergen.eggs: ['egg', 'eggs', 'yolk', 'yolks', 'mayonnaise', 'mayo', 'meringue', 'aioli', 'hollandaise', 'brioche'],
    Allergen.gluten: [
      'wheat', 'flour', 'bread', 'breadcrumbs', 'panko', 'pasta', 'spaghetti', 'penne', 'farfalle', 'fusilli',
      'linguine', 'fettuccine', 'tagliatelle', 'rigatoni', 'macaroni', 'orzo', 'lasagne', 'lasagna', 'noodles',
      'noodle', 'udon', 'ramen', 'couscous', 'bulgur', 'barley', 'rye', 'semolina', 'spelt', 'tortilla',
      'tortillas', 'wrap', 'wraps', 'pitta', 'pita', 'naan', 'soy sauce', 'seitan', 'croutons', 'beer', 'malt',
      'pastry', 'dough', 'crackers', 'biscuit', 'biscuits', 'cake', 'gnocchi', 'bagel', 'bun', 'buns', 'roll',
      'sourdough', 'ciabatta', 'baguette', 'focaccia', 'teriyaki sauce', 'hoisin', 'roux', 'pizza base',
      'oats', 'oat', 'porridge', 'granola',
    ],
    Allergen.soya: ['soy', 'soya', 'tofu', 'edamame', 'miso', 'tempeh', 'tamari', 'soybean', 'soybeans'],
    Allergen.peanuts: ['peanut', 'peanuts', 'groundnut', 'groundnuts', 'satay'],
    Allergen.treeNuts: [
      'almond', 'almonds', 'cashew', 'cashews', 'walnut', 'walnuts', 'pecan', 'pecans', 'pistachio', 'pistachios',
      'hazelnut', 'hazelnuts', 'macadamia', 'brazil nut', 'brazil nuts', 'pine nut', 'pine nuts', 'praline',
      'marzipan', 'frangipane', 'pesto', 'chestnut', 'chestnuts', 'nut', 'nuts',
    ],
    Allergen.fish: [
      'fish', 'salmon', 'tuna', 'cod', 'haddock', 'mackerel', 'sardine', 'sardines', 'anchovy', 'anchovies',
      'trout', 'tilapia', 'sea bass', 'seabass', 'halibut', 'pollock', 'hake', 'snapper', 'bream', 'worcestershire',
      'bonito', 'dashi', 'caesar',
    ],
    Allergen.crustaceans: [
      'prawn', 'prawns', 'shrimp', 'shrimps', 'crab', 'lobster', 'crayfish', 'langoustine', 'langoustines', 'scampi',
      'shrimp paste', 'krill',
    ],
    Allergen.molluscs: [
      'mussel', 'mussels', 'clam', 'clams', 'oyster', 'oysters', 'squid', 'octopus', 'scallop', 'scallops',
      'calamari', 'oyster sauce', 'snail', 'snails', 'cockles', 'whelks',
    ],
    Allergen.sesame: ['sesame', 'tahini', 'hummus', 'houmous', "za'atar", 'zaatar', 'gomasio', 'halva'],
    Allergen.mustard: ['mustard', 'dijon', 'wholegrain mustard'],
    Allergen.celery: ['celery', 'celeriac', 'stock', 'stock cube', 'bouillon', 'celery salt'],
    Allergen.lupin: ['lupin', 'lupine'],
    Allergen.sulphites: ['wine', 'sherry', 'port', 'dried apricot', 'dried apricots', 'sulphite', 'sulfite', 'prosecco', 'cider'],
  };

  /// Phrases that contain a keyword but do not carry that allergen.
  static const Map<Allergen, List<String>> _exclusions = {
    Allergen.milk: [
      'coconut milk', 'coconut cream', 'oat milk', 'oat cream', 'soy milk', 'soya milk', 'almond milk', 'rice milk',
      'cream of tartar', 'peanut butter', 'nut butter', 'almond butter', 'cashew butter', 'cocoa butter',
      'sunflower seed butter', 'seed butter', 'butter beans', 'butternut', 'dairy-free', 'dairy free', 'vegan',
      'plant-based', 'plant based', 'oat-based', 'non-dairy', 'cream crackers', 'coconut yogurt', 'coconut yoghurt',
      'soya yogurt', 'soy yogurt', 'buttercup', 'ice cream maker',
    ],
    Allergen.eggs: ['eggplant', 'egg-free', 'egg free', 'vegan mayo', 'vegan mayonnaise', 'flax egg', 'chia egg', 'rice noodles'],
    Allergen.gluten: [
      'gluten-free', 'gluten free', 'rice flour', 'corn flour', 'cornflour', 'chickpea flour', 'gram flour',
      'almond flour', 'coconut flour', 'buckwheat flour', 'tapioca flour', 'potato flour', 'rice noodles',
      'rice noodle', 'glass noodles', 'glass noodle', 'rice vermicelli', 'kelp noodles', 'konjac', 'shirataki',
      'corn tortilla', 'corn tortillas', 'rice paper', 'tamari', 'coconut aminos', 'cauliflower', 'lettuce wrap',
      'lettuce wraps', 'sweet roll', 'spring roll', 'gluten-free oats', 'gf oats',
    ],
    Allergen.soya: ['soy-free', 'soya-free', 'coconut aminos'],
    Allergen.treeNuts: ['nutmeg', 'coconut', 'butternut', 'doughnut', 'donut', 'nut-free', 'nut free', 'peanut', 'peanuts',
      'water chestnut', 'water chestnuts', 'nutritional yeast', 'tiger nut', 'sunflower seed pesto', 'seed pesto'],
    Allergen.fish: ['seaweed fish sauce', 'fishcake mould'],
    Allergen.molluscs: ['mushroom oyster sauce', 'mushroom "oyster" sauce', 'oyster mushroom', 'oyster mushrooms'],
    Allergen.celery: ['celery-free', 'celery free', 'stockpot', 'stock pot', 'in stock'],
    Allergen.sulphites: ['sulphite-free', 'portobello', 'portion', 'support', 'passport', 'port salut', 'wine-free',
      'alcohol-free', 'apple cider vinegar', 'cider vinegar'],
    Allergen.mustard: ['mustard-free'],
  };

  /// Labels that mean a product is made without the allergen, e.g.
  /// "dairy-free cheese" or "gluten-free breadcrumbs". The AI-declared
  /// allergens still apply on top of this.
  static const Map<Allergen, List<String>> _freeFrom = {
    Allergen.milk: ['dairy-free', 'dairy free', 'non-dairy', 'vegan', 'plant-based', 'plant based'],
    Allergen.eggs: ['egg-free', 'egg free', 'vegan'],
    Allergen.gluten: ['gluten-free', 'gluten free', ' gf '],
    Allergen.soya: ['soy-free', 'soya-free', 'soy free', 'soya free'],
    Allergen.peanuts: ['peanut-free', 'peanut free'],
    Allergen.treeNuts: ['nut-free', 'nut free'],
    Allergen.fish: ['fish-free', 'fish free', 'vegan', 'seaweed-based'],
    Allergen.crustaceans: ['shrimp-free', 'shellfish-free', 'crustacean-free'],
    Allergen.molluscs: ['mollusc-free'],
    Allergen.sesame: ['sesame-free', 'sesame free'],
    Allergen.mustard: ['mustard-free'],
    Allergen.celery: ['celery-free', 'celery free'],
    Allergen.sulphites: ['sulphite-free', 'sulfite-free'],
  };

  /// Allergens detected from the ingredient's name alone.
  static Set<Allergen> detect(String name) {
    final text = ' ${name.toLowerCase()} ';
    final found = <Allergen>{};
    _keywords.forEach((allergen, words) {
      if ((_freeFrom[allergen] ?? const <String>[]).any(text.contains)) return;
      var scrubbed = text;
      for (final ex in _exclusions[allergen] ?? const <String>[]) {
        scrubbed = scrubbed.replaceAll(ex, ' ');
      }
      for (final w in words) {
        if (RegExp('(?<![a-z])${RegExp.escape(w)}(?![a-z])').hasMatch(scrubbed)) {
          found.add(allergen);
          break;
        }
      }
    });
    return found;
  }

  static Set<Allergen> allergensOf(Ingredient i) => {...i.allergens, ...detect(i.name)};
}

/// Curated, widely used substitutions, used when the model did not supply
/// a safe swap. Keyed by allergen, then by keyword in the ingredient name.
const Map<Allergen, List<(String, String, String, String)>> _fallbackSwaps = {
  // (keyword, replacement name, category, why)
  Allergen.milk: [
    ('cream', 'Oat cream', 'Free-from', 'Same silky texture, no dairy'),
    ('cream', 'Coconut cream', 'World foods', 'Rich and silky, naturally dairy-free'),
    ('milk', 'Oat milk', 'Free-from', 'Neutral flavour, cooks like milk'),
    ('milk', 'Coconut milk drink', 'Free-from', 'Mild and creamy, dairy-free'),
    ('butter', 'Dairy-free spread', 'Free-from', 'Melts and browns like butter'),
    ('butter', 'Olive oil', 'Pantry', 'Use ¾ of the amount for frying and roasting'),
    ('parmesan', 'Nutritional yeast', 'Free-from', 'Nutty, cheesy flavour without dairy'),
    ('cheese', 'Dairy-free cheese', 'Free-from', 'Melts in the same way'),
    ('mozzarella', 'Dairy-free mozzarella', 'Free-from', 'Melts and stretches in the oven'),
    ('yogurt', 'Coconut yogurt', 'Free-from', 'Thick and tangy'),
    ('yoghurt', 'Coconut yogurt', 'Free-from', 'Thick and tangy'),
    ('ghee', 'Olive oil', 'Pantry', 'Works for frying and tempering spices'),
  ],
  Allergen.eggs: [
    ('mayo', 'Vegan mayo', 'Free-from', 'Creamy, egg-free'),
    ('egg', 'Flax egg (1 tbsp ground flaxseed + 3 tbsp water)', 'Free-from', 'Binds batters and coatings'),
  ],
  Allergen.gluten: [
    ('soy sauce', 'Tamari', 'World foods', 'Same umami, no gluten'),
    ('flour', 'Gluten-free flour blend', 'Free-from', 'Swap 1:1 by weight'),
    ('breadcrumbs', 'Gluten-free breadcrumbs', 'Free-from', 'Just as crunchy'),
    ('panko', 'Crushed cornflakes', 'Pantry', 'Just as crunchy when fried'),
    ('noodle', 'Rice noodles', 'World foods', 'Naturally gluten-free'),
    ('tortilla', 'Corn tortillas', 'World foods', 'Naturally gluten-free'),
    ('bread', 'Gluten-free bread', 'Free-from', 'Toast it for the best texture'),
    ('pasta', 'Gluten-free pasta', 'Free-from', 'Cook 1–2 min less than the packet says'),
    ('spaghetti', 'Gluten-free spaghetti', 'Free-from', 'Cook 1–2 min less than the packet says'),
    ('couscous', 'Quinoa', 'Pantry', 'Similar texture, gluten-free'),
  ],
  Allergen.soya: [
    ('soy sauce', 'Coconut aminos', 'World foods', 'Soy- and gluten-free, slightly sweeter'),
    ('tofu', 'Chickpeas', 'Pantry', 'Hearty, soya-free protein'),
    ('miso', 'Coconut aminos', 'World foods', 'Savoury depth without soya'),
  ],
  Allergen.peanuts: [
    ('peanut butter', 'Sunflower seed butter', 'Free-from', 'Same richness, peanut-free'),
    ('peanut', 'Toasted sunflower seeds', 'Pantry', 'Same crunch, peanut-free'),
    ('satay', 'Sunflower seed butter sauce', 'Free-from', 'Creamy, peanut-free'),
  ],
  Allergen.treeNuts: [
    ('pesto', 'Basil & sunflower seed pesto', 'Produce', 'Classic flavour, nut-free'),
    ('almond milk', 'Oat milk', 'Free-from', 'Neutral and nut-free'),
    ('', 'Toasted pumpkin seeds', 'Pantry', 'Toasty crunch, nut-free'),
  ],
  Allergen.fish: [
    ('fish sauce', 'Seaweed-based "fish" sauce', 'World foods', 'Salty umami from seaweed'),
    ('worcestershire', 'Vegan Worcestershire sauce', 'Free-from', 'Same tang, no anchovy'),
    ('', 'Chicken breast', 'Meat & fish', 'Season well and cook through fully'),
  ],
  Allergen.crustaceans: [
    ('paste', 'Shrimp-free curry paste', 'World foods', 'Check the label says "no shrimp"'),
    ('', 'Chicken breast strips', 'Meat & fish', 'Cook 2–3 minutes longer'),
  ],
  Allergen.molluscs: [
    ('oyster sauce', 'Mushroom "oyster" sauce', 'World foods', 'Rich and savoury, mollusc-free'),
    ('', 'King oyster mushrooms', 'Produce', 'Meaty texture, mollusc-free'),
  ],
  Allergen.sesame: [
    ('oil', 'Cold-pressed rapeseed oil', 'Pantry', 'Nutty finish, sesame-free'),
    ('tahini', 'Sunflower seed butter', 'Free-from', 'Same creaminess, sesame-free'),
    ('', 'Toasted pumpkin seeds', 'Pantry', 'Toasty crunch, sesame-free'),
  ],
  Allergen.mustard: [('', 'Extra lemon juice + honey', 'Produce', 'Keeps dressings bright')],
  Allergen.celery: [('stock', 'Celery-free stock cube', 'Pantry', 'Check the label for celery')],
  Allergen.sulphites: [('wine', 'Extra stock + squeeze of lemon', 'Pantry', 'Adds acidity without sulphites')],
};

class AllergyChecker {
  const AllergyChecker();

  /// One warning per (ingredient, allergen) clash, most severe first.
  List<AllergyWarning> check(Recipe recipe, DietProfile profile) {
    if (profile.allergies.isEmpty) return const [];
    final avoid = {for (final a in profile.allergies) a.allergen};
    final warnings = <AllergyWarning>[];

    for (final item in recipe.ingredients) {
      for (final allergen in AllergenLexicon.allergensOf(item.ingredient)) {
        final severity = profile.severityOf(allergen);
        if (severity == null) continue;
        warnings.add(AllergyWarning(
          item: item,
          allergen: allergen,
          severity: severity,
          swaps: safeSwapsFor(recipe, item.ingredient, allergen, avoid),
        ));
      }
    }
    warnings.sort((a, b) => b.severity.index.compareTo(a.severity.index));
    return warnings;
  }

  /// Model-suggested swaps first, then curated ones — each re-checked.
  List<SafeSwap> safeSwapsFor(Recipe recipe, Ingredient ingredient, Allergen clash, Set<Allergen> avoid) {
    bool safe(Ingredient r) => AllergenLexicon.allergensOf(r).intersection(avoid).isEmpty;
    final out = <SafeSwap>[];
    final seen = <String>{};

    for (final s in recipe.swaps[ingredient.id] ?? const <SafeSwap>[]) {
      if (safe(s.replacement) && seen.add(s.replacement.name.toLowerCase())) out.add(s);
    }
    final name = ingredient.name.toLowerCase();
    for (final (kw, rName, cat, why) in _fallbackSwaps[clash] ?? const <(String, String, String, String)>[]) {
      if (kw.isNotEmpty && !name.contains(kw)) continue;
      final r = Ingredient(id: _slug(rName), name: rName, category: cat);
      if (safe(r) && seen.add(rName.toLowerCase())) out.add(SafeSwap(replacement: r, why: why));
      if (out.length >= 3) break;
    }
    return out;
  }

  bool hasSevere(Recipe recipe, DietProfile profile) =>
      check(recipe, profile).any((w) => w.severity == Severity.severe);

  /// Applies chosen swaps (ingredient id → replacement) and rewrites step
  /// text so instructions name the new ingredient.
  Recipe applySwaps(Recipe recipe, Map<String, Ingredient> chosen) {
    if (chosen.isEmpty) return recipe;
    final ingredients = [
      for (final i in recipe.ingredients)
        chosen.containsKey(i.ingredient.id) ? i.withIngredient(chosen[i.ingredient.id]!) : i,
    ];
    final steps = [
      for (final s in recipe.steps) s.withInstruction(_rewrite(s.instruction, recipe, chosen)),
    ];
    return recipe.copyWith(ingredients: ingredients, steps: steps);
  }

  String _rewrite(String text, Recipe recipe, Map<String, Ingredient> chosen) {
    var out = text;
    for (final i in recipe.ingredients) {
      final swap = chosen[i.ingredient.id];
      if (swap == null) continue;
      final name = i.ingredient.name.toLowerCase();
      final full = RegExp(RegExp.escape(name), caseSensitive: false);
      final replacement = swap.name.toLowerCase();
      if (full.hasMatch(out)) {
        out = out.replaceAll(full, replacement);
        continue;
      }
      // Fall back to the head noun ("cream" in "Double cream").
      final head = name.split(' ').last;
      if (head.length >= 4) {
        out = out.replaceAll(RegExp('\\b${RegExp.escape(head)}\\b', caseSensitive: false), replacement);
      }
    }
    return out;
  }

  static String _slug(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
}
