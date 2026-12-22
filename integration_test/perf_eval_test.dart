// Repeated latency and quality measurements for the report (NF1).
//
//   flutter test integration_test/perf_eval_test.dart -d <simulator-id>
//
// Prints one machine-readable line per trial:
//   PERF|task|config|trial|seconds|details

import 'package:firebase_ai/firebase_ai.dart';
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
const _lat = 51.5432, _lng = -0.0039; // Stratford, London

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  void out(String task, String config, int trial, double s, String details) =>
      // ignore: avoid_print
      print('PERF|$task|$config|$trial|${s.toStringAsFixed(2)}|$details');

  const profile = DietProfile(allergies: [Allergy(Allergen.peanuts, Severity.severe)]);
  final missing = [
    for (final n in ['Penne pasta', 'Soy sauce', 'Spring onions', 'Green pepper'])
      RecipeIngredient(Ingredient(id: n, name: n), 1, ''),
  ];

  setUpAll(() async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await FirebaseAppCheck.instance.activate(providerApple: const AppleDebugProvider());
  });

  Future<(double, T?, Object?)> time<T>(Future<T> Function() f) async {
    final sw = Stopwatch()..start();
    try {
      final r = await f();
      return (sw.elapsedMilliseconds / 1000, r, null);
    } catch (e) {
      return (sw.elapsedMilliseconds / 1000, null, e);
    }
  }

  String err(Object e) {
    final m = e.toString().replaceAll('\n', ' ');
    return 'FAILED ${m.length > 120 ? m.substring(0, 120) : m}';
  }

  // ── Places: how often does one quick pass use Google Maps? ──
  testWidgets('places grounding', (tester) async {
    const format = '''
Reply with only a JSON object, no markdown:
{"summary": string (one short sentence),
 "places": [{"name": string, "address": string, "distanceKm": number, "openingHours": string (today's hours),
   "openNow": boolean, "rating": number (Google rating), "priceLevel": integer 1-4, "cuisine": string,
   "stocks": [string], "servesDish": boolean, "note": string (max 12 words)}]}
Use only real places from Google Maps. Omit fields you don't know.''';
    final items = missing.map((m) => m.ingredient.name).join(', ');
    final where = 'near latitude ${_lat.toStringAsFixed(3)}, longitude ${_lng.toStringAsFixed(3)}';
    final prompts = {
      'A-current': 'Find up to 6 grocery shops or supermarkets within walking distance $where where the user can buy: $items.\n'
          'Prefer shops that are open now and likely to stock everything. For each, list in "stocks" which of the '
          'requested items it is likely to sell.\n$format',
      'B-search-first': 'Search Google Maps for grocery shops and supermarkets within walking distance $where. '
          'Return up to 6 of them where the user can buy: $items.\n'
          'Prefer shops that are open now and likely to stock everything. For each, list in "stocks" which of the '
          'requested items it is likely to sell.\n$format',
    };
    GenerativeModel model(ThinkingConfig? thinking) => FirebaseAI.googleAI(useLimitedUseAppCheckTokens: true).generativeModel(
          model: _heavy,
          tools: [Tool.googleMaps()],
          toolConfig: ToolConfig(
            retrievalConfig: RetrievalConfig(latLng: LatLng(latitude: _lat, longitude: _lng), languageCode: 'en-GB'),
          ),
          systemInstruction: Content.system(
            'You find real places with the Google Maps tool. Always call Google Maps first and use only places it '
            'returns, with their real distance, hours and rating. Never answer from memory.',
          ),
          generationConfig: GenerationConfig(temperature: 0.2, thinkingConfig: thinking),
        );
    Future<void> trial(String variant, String level, int i) async {
      final thinking = level == 'default' ? null : ThinkingConfig.withThinkingLevel(ThinkingLevel.values.byName(level));
      final (s, res, e) = await time(() => model(thinking).generateContent([Content.text(prompts[variant]!)]));
      if (e != null || res == null) return out('places-pass', '$variant/$level', i, s, err(e ?? 'null'));
      final chunks = res.candidates.firstOrNull?.groundingMetadata?.groundingChunks ?? const <GroundingChunk>[];
      final grounded = chunks.where((c) => c.maps?.uri != null).length;
      final u = res.usageMetadata;
      out('places-pass', '$variant/$level', i, s,
          'grounded=$grounded in=${u?.promptTokenCount} out=${u?.candidatesTokenCount} think=${u?.thoughtsTokenCount} '
          'tool=${u?.toolUsePromptTokenCount}');
    }

    await Future.wait([
      for (var i = 1; i <= 4; i++) ...[trial('A-current', 'low', i), trial('B-search-first', 'low', i)],
    ]);
    await Future.wait([for (var i = 1; i <= 2; i++) trial('A-current', 'default', i)]);

    // End to end through the app's PlaceFinder (low pass + Maps fallback + parsing).
    for (var i = 1; i <= 3; i++) {
      final finder = PlaceFinder(GenieConfig.fixed({}));
      final (s, r, e) = await time(() => finder.findShops(const SearchArea.coords(_lat, _lng), missing: missing));
      out('shops-e2e', 'app-defaults', i, s,
          e != null ? err(e) : '${r!.places.length} places, ${r.places.where((p) => p.mapsUri != null).length} linked');
      if (i == 3) {
        final (s2, r2, _) = await time(() => finder.findShops(const SearchArea.coords(_lat, _lng), missing: missing));
        out('shops-e2e', 'cache-hit', 1, s2, '${r2?.places.length} places');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 12)));

  // ── Recipes and mood: default thinking vs the tuned "low" level ──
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
    for (final thinking in ['', 'low']) {
      final tag = thinking.isEmpty ? 'default' : thinking;
      for (var i = 1; i <= 3; i++) {
        final genie = GenieService(GenieConfig.fixed({'genie_model': _heavy, 'genie_thinking': thinking}));
        final (s, r, e) = await time(() => genie.fromVideo(link, profile));
        out('video', tag, i, s, e != null ? err(e) : '"${r!.title}" ${r.ingredients.length} ingr ${r.steps.length} steps');
      }
      for (var i = 1; i <= 3; i++) {
        final genie = GenieService(GenieConfig.fixed({'genie_model': _heavy, 'genie_thinking': thinking}));
        final (s, r, e) = await time(() => genie.recipeForIdea(idea, 'cosy pasta in 25 minutes', profile));
        out('idea', tag, i, s, e != null ? err(e) : '"${r!.title}" ${r.ingredients.length} ingr ${r.steps.length} steps');
      }
    }
    for (var i = 1; i <= 3; i++) {
      final genie = GenieService(GenieConfig.fixed({}));
      final (s, r, e) = await time(() => genie.suggestByMood('something spicy and vegetarian in 20 minutes', profile));
      out('mood', 'app-defaults', i, s, e != null ? err(e) : r!.ideas.map((x) => '${x.title} ${x.minutes}m').join('; '));
      if (i == 3 && r != null) {
        genie.prefetchIdea(r.ideas.first, 'something spicy and vegetarian in 20 minutes', profile);
        await Future<void>.delayed(const Duration(seconds: 5));
        final (s2, r2, e2) = await time(() => genie.recipeForIdea(r.ideas.first, 'something spicy and vegetarian in 20 minutes', profile));
        out('idea-tap', 'prefetched-after-5s', 1, s2, e2 != null ? err(e2) : '"${r2!.title}"');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 15)));
}
