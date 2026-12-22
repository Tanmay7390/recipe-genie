// End-to-end check against the real Firebase project. Creates a throwaway
// account, exercises Firestore rules, Gemini and Maps grounding, then deletes
// the account and all of its data.
//
//   flutter test integration_test/backend_smoke_test.dart -d <simulator-id>

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:recipe_genie/firebase_options.dart';
import 'package:recipe_genie/models/models.dart';
import 'package:recipe_genie/services/allergy_checker.dart';
import 'package:recipe_genie/services/genie_config.dart';
import 'package:recipe_genie/services/genie_service.dart';
import 'package:recipe_genie/services/place_finder.dart';
import 'package:recipe_genie/services/user_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('backend smoke test', (tester) async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await FirebaseAppCheck.instance.activate(
      providerApple: const AppleDebugProvider(),
      providerAndroid: const AndroidDebugProvider(),
    );
    final config = await GenieConfig.load();
    // ignore: avoid_print
    void log(String s) => print('SMOKE: $s');
    log('models: ${config.model} / ${config.fastModel} / ${config.placesModel}');

    final auth = FirebaseAuth.instance;
    final email = 'smoke-${DateTime.now().millisecondsSinceEpoch}@example.com';
    final cred = await auth.createUserWithEmailAndPassword(email: email, password: 'Smoke-test-12345');
    final uid = cred.user!.uid;
    log('auth OK');
    final repo = UserRepository(uid);

    try {
      await repo.createUser(name: 'Smoke Test', email: email);
      await repo.setConsent(true);
      const profile = DietProfile(
        dietType: DietType.vegetarian,
        allergies: [Allergy(Allergen.peanuts, Severity.severe), Allergy(Allergen.milk, Severity.moderate)],
      );
      await repo.saveDiet(profile);
      final readBack = await repo.watchDiet().first;
      expect(readBack?.severityOf(Allergen.peanuts), Severity.severe);
      log('firestore rules + diet OK');

      final genie = GenieService(config);
      final sw = Stopwatch()..start();
      final mood = await genie.suggestByMood('something quick and cosy in 20 minutes', profile);
      log('mood OK in ${sw.elapsedMilliseconds} ms: ${mood.ideas.map((i) => '${i.title} (${i.minutes} min)').join(', ')}');
      expect(mood.ideas, isNotEmpty);
      expect(mood.ideas.every((i) => i.minutes <= 20), isTrue);

      sw.reset();
      final recipe = await genie.recipeForIdea(mood.ideas.first, 'something quick and cosy in 20 minutes', profile);
      log('recipe OK in ${sw.elapsedMilliseconds} ms: "${recipe.title}", '
          '${recipe.ingredients.length} ingredients, ${recipe.steps.length} steps, ${recipe.nutrition.calories} kcal');
      expect(recipe.ingredients, isNotEmpty);
      expect(recipe.steps, isNotEmpty);
      final warnings = const AllergyChecker().check(recipe, profile);
      log('allergy warnings: ${warnings.map((w) => '${w.item.ingredient.name}→${w.allergen.label}').join(', ')}');

      await repo.recordOpened(recipe);
      log('recipe saved to history OK');

      try {
        sw.reset();
        final places = await PlaceFinder(config).findShops(const SearchArea.named('Stratford, London E15'));
        log('maps OK in ${sw.elapsedMilliseconds} ms: ${places.places.length} places, ${places.sources.length} sources; '
            'first: ${places.places.isEmpty ? '-' : places.places.first.name}');
      } catch (e) {
        log('maps FAILED: $e');
      }
    } finally {
      await repo.deleteEverything();
      await auth.currentUser?.delete();
      log('cleanup OK');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
