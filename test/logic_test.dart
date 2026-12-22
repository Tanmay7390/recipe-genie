import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_genie/models/models.dart';
import 'package:recipe_genie/services/allergy_checker.dart';
import 'package:recipe_genie/services/genie_service.dart';
import 'package:recipe_genie/services/link_parser.dart';
import 'package:recipe_genie/services/voice_service.dart';

Recipe _recipe(List<(String, Set<Allergen>)> items, {List<String> steps = const [], Map<String, List<SafeSwap>> swaps = const {}}) {
  var n = 0;
  return Recipe(
    id: 'r1',
    title: 'Test dish',
    subtitle: 'For tests',
    emoji: '🍝',
    servings: 2,
    totalMinutes: 20,
    nutrition: const Nutrition(calories: 600, protein: 20, carbs: 70, fat: 25),
    difficulty: Difficulty.values.first,
    costPerServing: 2.5,
    cuisine: 'Italian',
    ingredients: [
      for (final (name, allergens) in items)
        RecipeIngredient(Ingredient(id: 'i${n++}', name: name, allergens: allergens), 100, 'g'),
    ],
    steps: [for (final s in steps) RecipeStep(instruction: s)],
    swaps: swaps,
    source: const RecipeSource(kind: SourceKind.mood, prompt: 'test'),
    createdAt: DateTime(2026, 1, 1),
  );
}

void main() {
  group('LinkParser', () {
    test('recognises TikTok links and the creator handle', () {
      final l = LinkParser.parse('https://www.tiktok.com/@chef.anna/video/7300000000000000000');
      expect(l?.platform, SourcePlatform.tiktok);
      expect(l?.creator, '@chef.anna');
    });

    test('recognises short TikTok links', () {
      expect(LinkParser.parse('https://vm.tiktok.com/ZMabc123/')?.platform, SourcePlatform.tiktok);
    });

    test('accepts Instagram reels and posts but not profiles', () {
      expect(LinkParser.parse('https://www.instagram.com/reel/C1abcDEF/?igsh=x')?.platform, SourcePlatform.instagram);
      expect(LinkParser.parse('https://instagram.com/p/C1abcDEF/')?.platform, SourcePlatform.instagram);
      expect(LinkParser.parse('https://www.instagram.com/somechef/'), isNull);
    });

    test('extracts YouTube ids from every common form', () {
      expect(LinkParser.parse('https://youtu.be/dQw4w9WgXcQ?si=abc')?.youtubeId, 'dQw4w9WgXcQ');
      expect(LinkParser.parse('https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=30')?.youtubeId, 'dQw4w9WgXcQ');
      expect(LinkParser.parse('https://youtube.com/shorts/dQw4w9WgXcQ')?.youtubeId, 'dQw4w9WgXcQ');
      expect(LinkParser.parse('https://m.youtube.com/watch?v=dQw4w9WgXcQ')?.youtubeId, 'dQw4w9WgXcQ');
      expect(LinkParser.parse('https://www.youtube.com/@channel'), isNull);
    });

    test('finds a link inside shared text', () {
      const shared = 'Check this out! https://www.tiktok.com/@cook/video/123 #food';
      expect(LinkParser.looksLikeLink(shared), isTrue);
      expect(LinkParser.parse(shared)?.platform, SourcePlatform.tiktok);
    });

    test('mood text is not a link and unsupported sites are rejected', () {
      expect(LinkParser.looksLikeLink('something spicy in 20 minutes'), isFalse);
      expect(LinkParser.parse('https://example.com/recipe'), isNull);
    });
  });

  group('AllergenLexicon', () {
    test('detects common allergens from names', () {
      expect(AllergenLexicon.detect('Double cream'), contains(Allergen.milk));
      expect(AllergenLexicon.detect('Parmesan, grated'), contains(Allergen.milk));
      expect(AllergenLexicon.detect('Spaghetti'), contains(Allergen.gluten));
      expect(AllergenLexicon.detect('Soy sauce'), containsAll([Allergen.soya, Allergen.gluten]));
      expect(AllergenLexicon.detect('Raw king prawns'), contains(Allergen.crustaceans));
      expect(AllergenLexicon.detect('Toasted sesame oil'), contains(Allergen.sesame));
      expect(AllergenLexicon.detect('2 eggs'), contains(Allergen.eggs));
    });

    test('does not flag look-alike ingredients', () {
      expect(AllergenLexicon.detect('Coconut milk'), isNot(contains(Allergen.milk)));
      expect(AllergenLexicon.detect('Peanut butter'), isNot(contains(Allergen.milk)));
      expect(AllergenLexicon.detect('Peanut butter'), contains(Allergen.peanuts));
      expect(AllergenLexicon.detect('Butternut squash'), isEmpty);
      expect(AllergenLexicon.detect('Nutmeg'), isEmpty);
      expect(AllergenLexicon.detect('Eggplant'), isEmpty);
      expect(AllergenLexicon.detect('Rice noodles'), isNot(contains(Allergen.gluten)));
      expect(AllergenLexicon.detect('Portobello mushrooms'), isEmpty);
    });

    test('free-from labels clear only their own allergen', () {
      expect(AllergenLexicon.detect('Dairy-free cheese'), isNot(contains(Allergen.milk)));
      expect(AllergenLexicon.detect('Gluten-free breadcrumbs'), isNot(contains(Allergen.gluten)));
      expect(AllergenLexicon.detect('Gluten-free soy sauce'), contains(Allergen.soya));
    });

    test('declared allergens are always kept', () {
      const i = Ingredient(id: 'x', name: 'Curry paste', allergens: {Allergen.crustaceans});
      expect(AllergenLexicon.allergensOf(i), contains(Allergen.crustaceans));
    });
  });

  group('AllergyChecker', () {
    const checker = AllergyChecker();
    const profile = DietProfile(allergies: [Allergy(Allergen.milk, Severity.severe), Allergy(Allergen.gluten, Severity.mild)]);

    test('no allergies means no warnings', () {
      expect(checker.check(_recipe([('Butter', {})]), const DietProfile()), isEmpty);
    });

    test('warns per clashing ingredient, most severe first', () {
      final r = _recipe([('Spaghetti', {}), ('Double cream', {}), ('Garlic', {})]);
      final w = checker.check(r, profile);
      expect(w.map((x) => x.item.ingredient.name), ['Double cream', 'Spaghetti']);
      expect(w.first.severity, Severity.severe);
      expect(checker.hasSevere(r, profile), isTrue);
    });

    test('every suggested swap is safe for all of the user\'s allergies', () {
      final r = _recipe([('Double cream', {}), ('Spaghetti', {}), ('Butter', {}), ('Soy sauce', {})]);
      for (final w in checker.check(r, profile)) {
        expect(w.swaps, isNotEmpty, reason: 'no swap for ${w.item.ingredient.name}');
        for (final s in w.swaps) {
          final hits = AllergenLexicon.allergensOf(s.replacement).intersection({Allergen.milk, Allergen.gluten});
          expect(hits, isEmpty, reason: '${s.replacement.name} is not safe');
        }
      }
    });

    test('unsafe model-suggested swaps are dropped', () {
      final r = _recipe(
        [('Double cream', {})],
        swaps: {
          'i0': [
            const SafeSwap(replacement: Ingredient(id: 's', name: 'Crème fraîche'), why: 'tangy'),
            const SafeSwap(replacement: Ingredient(id: 't', name: 'Coconut cream'), why: 'rich'),
          ],
        },
      );
      final names = checker.check(r, profile).single.swaps.map((s) => s.replacement.name).toList();
      expect(names, isNot(contains('Crème fraîche')));
      expect(names.first, 'Coconut cream');
    });

    test('applying a swap updates ingredients and step text', () {
      final r = _recipe([('Double cream', {})], steps: ['Stir in the double cream and simmer.', 'Add a splash more cream.']);
      final out = checker.applySwaps(r, {'i0': const Ingredient(id: 'oc', name: 'Coconut cream')});
      expect(out.ingredients.single.ingredient.name, 'Coconut cream');
      expect(out.steps[0].instruction, 'Stir in the coconut cream and simmer.');
      expect(out.steps[1].instruction, 'Add a splash more coconut cream.');
    });
  });

  group('Voice commands', () {
    test('maps short phrases to commands', () {
      expect(parseVoiceCommand('next'), VoiceCommand.next);
      expect(parseVoiceCommand('Next step please'), VoiceCommand.next);
      expect(parseVoiceCommand('go back'), VoiceCommand.back);
      expect(parseVoiceCommand('repeat that'), VoiceCommand.repeat);
      expect(parseVoiceCommand('start the timer'), VoiceCommand.startTimer);
      expect(parseVoiceCommand('pause the timer'), VoiceCommand.pauseTimer);
      expect(parseVoiceCommand('ingredients'), VoiceCommand.ingredients);
      expect(parseVoiceCommand('I\'m finished'), VoiceCommand.finish);
    });

    test('longer questions go to Genie', () {
      expect(parseVoiceCommand('is it too salty what should I do'), VoiceCommand.question);
      expect(parseVoiceCommand('how do I know the chicken is cooked'), VoiceCommand.question);
    });
  });

  group('Mood time limits (BR4)', () {
    test('reads time limits from the prompt', () {
      expect(GenieService.parseMaxMinutes('something quick in 15 minutes'), 15);
      expect(GenieService.parseMaxMinutes('pasta, 20-min max'), 20);
      expect(GenieService.parseMaxMinutes('done in half an hour'), 30);
      expect(GenieService.parseMaxMinutes('I have an hour'), 60);
      expect(GenieService.parseMaxMinutes('comfort food'), isNull);
    });
  });

  group('Models', () {
    test('recipe survives a JSON round trip', () {
      final r = _recipe([('Double cream', {Allergen.milk}), ('Spaghetti', {Allergen.gluten})], steps: ['Boil', 'Stir']);
      final back = Recipe.fromJson(r.toJson());
      expect(back.title, r.title);
      expect(back.ingredients.map((i) => i.ingredient.name), ['Double cream', 'Spaghetti']);
      expect(back.ingredients.first.ingredient.allergens, {Allergen.milk});
      expect(back.steps.map((s) => s.instruction), ['Boil', 'Stir']);
      expect(back.nutrition.calories, 600);
      expect(back.source.kind, SourceKind.mood);
    });

    test('diet profile survives a JSON round trip', () {
      const p = DietProfile(
        dietType: DietType.vegetarian,
        dailyCalorieGoal: 1800,
        allergies: [Allergy(Allergen.peanuts, Severity.severe)],
      );
      final back = DietProfile.fromJson(p.toJson());
      expect(back.dietType, DietType.vegetarian);
      expect(back.dailyCalorieGoal, 1800);
      expect(back.severityOf(Allergen.peanuts), Severity.severe);
    });

    test('quantities format as kitchen fractions', () {
      expect(formatQuantity(0.5), '½');
      expect(formatQuantity(1.25), '1¼');
      expect(formatQuantity(2), '2');
      expect(formatQuantity(12.4), '12');
    });
  });
}
