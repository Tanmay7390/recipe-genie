// Speed/quality benchmark of AI settings against the real project.
//
//   flutter test integration_test/ai_benchmark_test.dart -d <simulator-id>

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:recipe_genie/firebase_options.dart';
import 'package:recipe_genie/models/models.dart';
import 'package:recipe_genie/services/genie_config.dart';
import 'package:recipe_genie/services/genie_service.dart';
import 'package:recipe_genie/services/link_parser.dart';
import 'package:recipe_genie/services/place_finder.dart';

const _heavy = 'gemini-4-hydrogen';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // ignore: avoid_print
  void log(String s) => print('BENCH: $s');

  const profile = DietProfile(allergies: [Allergy(Allergen.peanuts, Severity.severe)]);
  const area = SearchArea.coords(51.5432, -0.0039); // Stratford, London
  final missing = [
    for (final n in ['Penne pasta', 'Soy sauce', 'Spring onions', 'Green pepper'])
      RecipeIngredient(Ingredient(id: n, name: n), 1, ''),
  ];

  setUpAll(() async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await FirebaseAppCheck.instance.activate(providerApple: const AppleDebugProvider());
  });

  Future<void> timed(String name, Future<String> Function() f) async {
    final sw = Stopwatch()..start();
    try {
      final summary = await f();
      log('${name.padRight(34)} ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1).padLeft(5)} s  $summary');
    } catch (e) {
      final msg = e.toString();
      log('${name.padRight(34)} ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1).padLeft(5)} s  FAILED: '
          '${msg.length > 160 ? msg.substring(0, 160) : msg}');
    }
  }

  testWidgets('places', (tester) async {
    final shared = PlaceFinder(GenieConfig.fixed({}));
    await timed('restaurants (app defaults)', () async {
      final r = await shared.findRestaurants(area);
      return '${r.places.length} places, ${r.places.where((p) => p.mapsUri != null).length} linked to Maps: '
          '${r.places.take(3).map((p) => '${p.name} ${p.rating ?? '?'}★').join('; ')}';
    });
    for (final (name, finder) in [('shops (app defaults)', shared), ('shops again (cache)', shared)]) {
      await timed(name, () async {
        final r = await finder.findShops(area, missing: missing);
        final linked = r.places.where((p) => p.mapsUri != null).length;
        return '${r.places.length} places, $linked linked to Maps, ${r.sources.length} sources: '
            '${r.places.take(3).map((p) => '${p.name} ${p.distanceKm ?? '?'}km').join('; ')}';
      });
    }
  }, timeout: const Timeout(Duration(minutes: 10)));

  testWidgets('recipes', (tester) async {
    final link = LinkParser.parse('https://www.youtube.com/shorts/OAZpSsu03VA')!;
    const idea = MoodIdea(
      title: 'Creamy Tomato and Spinach Penne',
      description: 'Penne in a creamy tomato sauce with wilted spinach',
      emoji: '🍝',
      minutes: 25,
      calories: 600,
      cuisine: 'Italian',
      why: 'Cosy and quick',
      diets: {},
      mainIngredients: ['penne', 'tomato', 'spinach', 'cream'],
    );
    for (final (model, thinking) in [
      (_heavy, 'low'),
    ]) {
      final genie = GenieService(GenieConfig.fixed({'genie_model': model, 'genie_thinking': thinking}));
      final tag = '$model/${thinking.isEmpty ? 'default' : thinking}';
      await timed('video $tag', () async {
        final r = await genie.fromVideo(link, profile);
        return '"${r.title}" ${r.ingredients.length} ingr, ${r.steps.length} steps, '
            '${r.steps.where((s) => s.videoTimestampSec != null).length} timestamps; '
            'ingr: ${r.ingredients.map((i) => i.ingredient.name).take(6).join(', ')}';
      });
      await timed('idea $tag', () async {
        final r = await genie.recipeForIdea(idea, 'cosy pasta in 25 minutes', profile);
        return '"${r.title}" ${r.totalMinutes} min, ${r.ingredients.length} ingr, ${r.steps.length} steps, '
            '${r.nutrition.calories} kcal';
      });
    }
  }, timeout: const Timeout(Duration(minutes: 15)));

  testWidgets('mood', (tester) async {
    final genie = GenieService(GenieConfig.fixed({}));
    const prompt = 'something spicy and vegetarian in 20 minutes';
    late MoodResult m;
    await timed('mood (app defaults)', () async {
      m = await genie.suggestByMood(prompt, profile);
      return m.ideas.map((i) => '${i.title} (${i.minutes}m)').join('; ');
    });
    genie.prefetchIdea(m.ideas.first, prompt, profile);
    await Future<void>.delayed(const Duration(seconds: 5)); // user reads the ideas
    await timed('tap top idea after 5 s (prefetched)', () async {
      final r = await genie.recipeForIdea(m.ideas.first, prompt, profile);
      return '"${r.title}" ${r.ingredients.length} ingr, ${r.steps.length} steps';
    });
  }, timeout: const Timeout(Duration(minutes: 5)));
}
