// Which model and thinking level gives Maps-grounded places fastest?
//
//   flutter test integration_test/places_model_eval_test.dart -d <simulator-id>
//
// Prints: PERF|places-model|<model>/<level>|<trial>|<seconds>|grounded=<n> ...

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:recipe_genie/firebase_options.dart';

const _lat = 51.5432, _lng = -0.0039;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await FirebaseAppCheck.instance.activate(providerApple: const AppleDebugProvider());
  });

  testWidgets('places model and thinking level', (tester) async {
    const prompt = 'Search Google Maps for grocery shops and supermarkets within walking distance near latitude 51.543, '
        'longitude -0.004. Return up to 6 of them where the user can buy: Penne pasta, Soy sauce, Spring onions, '
        'Green pepper.\nPrefer shops that are open now and likely to stock everything.\n'
        'Reply with only a JSON object, no markdown: {"summary": string, "places": [{"name": string, '
        '"distanceKm": number, "openNow": boolean, "rating": number, "stocks": [string]}]}\n'
        'Use only real places from Google Maps.';
    Future<void> trial(String model, String level, int i) async {
      final thinking = level == 'default' ? null : ThinkingConfig.withThinkingLevel(ThinkingLevel.values.byName(level));
      final m = FirebaseAI.googleAI(useLimitedUseAppCheckTokens: true).generativeModel(
        model: model,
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
      final sw = Stopwatch()..start();
      try {
        final res = await m.generateContent([Content.text(prompt)]).timeout(const Duration(seconds: 90));
        final chunks = res.candidates.firstOrNull?.groundingMetadata?.groundingChunks ?? const <GroundingChunk>[];
        final u = res.usageMetadata;
        // ignore: avoid_print
        print('PERF|places-model|$model/$level|$i|${(sw.elapsedMilliseconds / 1000).toStringAsFixed(2)}|'
            'grounded=${chunks.where((c) => c.maps?.uri != null).length} in=${u?.promptTokenCount} '
            'out=${u?.candidatesTokenCount} think=${u?.thoughtsTokenCount}');
      } catch (e) {
        final m = e.toString().replaceAll('\n', ' ');
        // ignore: avoid_print
        print('PERF|places-model|$model/$level|$i|${(sw.elapsedMilliseconds / 1000).toStringAsFixed(2)}|'
            'FAILED ${m.length > 140 ? m.substring(0, 140) : m}');
      }
    }

    await Future.wait([
      for (var i = 1; i <= 3; i++) ...[
        trial('gemini-4-hydrogen', 'medium', i),
        trial('gemini-3.5-flash', 'default', i),
        trial('gemini-3.5-flash', 'low', i),
      ],
      for (var i = 1; i <= 2; i++) trial('gemini-3.5-flash-lite', 'default', i),
    ]);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
