// Drives the real app through its main screens against the live Firebase
// project and prints `SHOT|<name>` when each screen is ready, so a host
// script can capture the simulator (see tool/shots.sh).
// Uses a throwaway account with a severe dairy allergy and deletes it after.
//
//   bash tool/shots.sh <simulator-id>

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:recipe_genie/app.dart';
import 'package:recipe_genie/firebase_options.dart';
import 'package:recipe_genie/models/models.dart';
import 'package:recipe_genie/screens/cooking/cooking_screen.dart';
import 'package:recipe_genie/screens/genie/mood_results_screen.dart';
import 'package:recipe_genie/screens/nearby/nearby_screen.dart';
import 'package:recipe_genie/screens/profile/allergy_editor_screen.dart';
import 'package:recipe_genie/screens/recipe/recipe_screen.dart';
import 'package:recipe_genie/services/genie_config.dart';
import 'package:recipe_genie/services/link_parser.dart';
import 'package:recipe_genie/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _video = String.fromEnvironment('VIDEO_URL', defaultValue: 'https://www.youtube.com/shorts/OAZpSsu03VA');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture app screens', (tester) async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await FirebaseAppCheck.instance.activate(
      providerApple: const AppleDebugProvider(),
      providerAndroid: const AndroidDebugProvider(),
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final config = await GenieConfig.load();
    final state = AppState(prefs: prefs, config: config);

    Future<void> wait(Duration d) async {
      final end = DateTime.now().add(d);
      while (DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    }

    Future<void> shot(String name) async {
      await wait(const Duration(milliseconds: 1500)); // let transitions finish
      // ignore: avoid_print
      print('SHOT|$name');
      await wait(const Duration(seconds: 4)); // host captures meanwhile
    }

    NavigatorState nav() => tester.state<NavigatorState>(find.byType(Navigator).first);

    Future<void> open(Widget page) async {
      nav().push(CupertinoPageRoute<void>(builder: (_) => page));
      await wait(const Duration(milliseconds: 800));
    }

    Future<void> back() async {
      nav().pop();
      await wait(const Duration(milliseconds: 800));
    }

    await tester.pumpWidget(RecipeGenieApp(state: state));
    await wait(const Duration(seconds: 2));

    final stamp = DateTime.now().millisecondsSinceEpoch;
    const password = 'Shots-test-12345';
    await state.register(name: 'Priya', email: 'shots-$stamp@example.com', password: password);
    try {
      while (state.userDoc == null) {
        await wait(const Duration(milliseconds: 200));
      }
      await state.setConsent(true);
      await state.upsertAllergy(const Allergy(Allergen.milk, Severity.severe));
      await state.upsertAllergy(const Allergy(Allergen.peanuts, Severity.mild));
      await state.completeSetup();
      // Speech permission cannot be pre-granted on the simulator, and its
      // system prompt would cover later screens.
      await state.setVoiceCommands(false);
      await wait(const Duration(seconds: 3));
      await shot('01_home');

      await open(const AllergyEditorScreen());
      await shot('02_allergies');
      await back();

      // F3: mood → three ideas → recipe, with the dairy warning (F4).
      const mood = 'Something creamy and comforting in 20 minutes';
      final ideas = await state.genie.suggestByMood(mood, state.profile);
      await open(MoodResultsScreen(prompt: mood, result: ideas, mode: InputMode.chat));
      await shot('03_mood_ideas');
      final creamy = await state.genie.recipeForIdea(ideas.ideas.first, mood, state.profile);
      await back();
      await open(RecipeScreen(recipe: creamy));
      await shot('04_recipe_top');
      // The app tailors recipes to the profile, so the one above is dairy-free.
      // To show the guard (F4), make a recipe without the profile, as a
      // creator's video would be, and open it as the dairy-allergic user.
      const plain = 'Classic creamy carbonara';
      final plainIdeas = await state.genie.suggestByMood(plain, const DietProfile());
      final risky = await state.genie.recipeForIdea(plainIdeas.ideas.first, plain, const DietProfile());
      await back();
      await open(RecipeScreen(recipe: risky));
      final warning = find.textContaining('of your allergens');
      for (var i = 0; i < 15 && warning.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -300));
        await wait(const Duration(milliseconds: 300));
      }
      if (warning.evaluate().isNotEmpty) {
        await tester.ensureVisible(warning.first);
        await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 220));
      }
      await wait(const Duration(milliseconds: 600));
      await shot('05_recipe_warning');

      await back();
      await open(CookingScreen(recipe: creamy));
      await tester.tap(find.text("Let's cook"));
      await wait(const Duration(seconds: 2));
      await shot('06_cooking');
      await back();

      // F2: recipe from a YouTube Short, credited to its creator.
      final link = LinkParser.parse(_video)!;
      final fromVideo = await state.genie.fromVideo(link, state.profile);
      await open(RecipeScreen(recipe: fromVideo));
      await shot('07_video_recipe');
      await back();

      // Home again, now with recently opened recipes.
      await state.addHistory(creamy);
      await state.addHistory(fromVideo);
      await wait(const Duration(seconds: 3));
      await shot('09_home_recent');

      // F6: shops for missing ingredients, grounded in Google Maps.
      // ignore: avoid_print
      print('GRANT|location'); // the host grants location before Nearby asks
      await wait(const Duration(seconds: 4));
      await open(NearbyScreen(standalone: true, dish: creamy, missing: creamy.ingredients.take(3).toList()));
      for (var i = 0; i < 90 && find.textContaining('min').evaluate().length < 2; i++) {
        await wait(const Duration(seconds: 1));
      }
      await wait(const Duration(seconds: 2));
      await shot('08_nearby');
      await back();
    } finally {
      await state.deleteAccount(password);
    }
  });
}
