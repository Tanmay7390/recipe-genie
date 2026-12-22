// Diagnostic run of the AI recipe paths against the real project. No account
// is created. Override the video with --dart-define=VIDEO_URL=<link>.
//
//   flutter test integration_test/genie_debug_test.dart -d <simulator-id>

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:recipe_genie/firebase_options.dart';
import 'package:recipe_genie/models/models.dart';
import 'package:recipe_genie/services/genie_config.dart';
import 'package:recipe_genie/services/genie_service.dart';
import 'package:recipe_genie/services/link_parser.dart';

const _videoUrl = String.fromEnvironment('VIDEO_URL', defaultValue: 'https://www.youtube.com/shorts/OAZpSsu03VA');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // ignore: avoid_print
  void log(String s) => print('DIAG: $s');

  late GenieService genie;
  const profile = DietProfile(allergies: [Allergy(Allergen.peanuts, Severity.severe)]);

  setUpAll(() async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await FirebaseAppCheck.instance.activate(
      providerApple: const AppleDebugProvider(),
      providerAndroid: const AndroidDebugProvider(),
    );
    genie = GenieService(await GenieConfig.load());
  });

  Future<void> run(String name, Future<Recipe> Function() f) async {
    final sw = Stopwatch()..start();
    try {
      final r = await f();
      log('$name OK in ${sw.elapsedMilliseconds} ms: "${r.title}" by ${r.source.creator}, '
          '${r.ingredients.length} ingredients, ${r.steps.length} steps');
    } on GenieException catch (e) {
      log('$name FAILED in ${sw.elapsedMilliseconds} ms: $e');
    }
  }

  testWidgets('video', (tester) async {
    await run('video', () => genie.fromVideo(LinkParser.parse(_videoUrl)!, profile));
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('mood → recipe', (tester) async {
    const prompt = 'cosy pasta in 25 minutes';
    final mood = await genie.suggestByMood(prompt, profile);
    log('mood ideas: ${mood.ideas.map((i) => i.title).join(', ')}');
    await run('idea recipe', () => genie.recipeForIdea(mood.ideas.first, prompt, profile));
  }, timeout: const Timeout(Duration(minutes: 4)));
}
