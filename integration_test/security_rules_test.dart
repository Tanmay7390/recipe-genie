// Security and data-rights acceptance tests against the real Firebase project
// (NF3, BR3, F1.4, AT1.2 and AT1.5). Creates two throwaway accounts and deletes
// both, with all of their data, at the end.
//
//   flutter test integration_test/security_rules_test.dart -d <simulator-id>

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:recipe_genie/firebase_options.dart';
import 'package:recipe_genie/models/models.dart';
import 'package:recipe_genie/services/user_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('security rules and data rights', (tester) async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await FirebaseAppCheck.instance.activate(
      providerApple: const AppleDebugProvider(),
      providerAndroid: const AndroidDebugProvider(),
    );
    final auth = FirebaseAuth.instance;
    final db = FirebaseFirestore.instance;
    // ignore: avoid_print
    void log(String s) => print('SECURITY: $s');

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final emailA = 'rules-a-$stamp@example.com';
    final emailB = 'rules-b-$stamp@example.com';
    const password = 'Rules-test-12345';
    const profile = DietProfile(allergies: [Allergy(Allergen.peanuts, Severity.severe)]);

    // Every denial must come from the security rules, so the allowed
    // operations below run under the same App Check and network conditions.
    Future<void> expectDenied(Future<Object?> Function() op, String what) async {
      try {
        await op();
        fail('$what was allowed');
      } on FirebaseException catch (e) {
        expect(e.code, 'permission-denied', reason: what);
        log('$what: denied (${e.code})');
      }
    }

    final a = await auth.createUserWithEmailAndPassword(email: emailA, password: password);
    final uidA = a.user!.uid;
    final repoA = UserRepository(uidA);
    final userA = db.collection('users').doc(uidA);
    log('AT1.1 account A created');

    try {
      await repoA.createUser(name: 'Rules A', email: emailA);

      // F1.4: no health data is stored before explicit consent.
      await expectDenied(() => repoA.saveDiet(profile), 'F1.4 diet write before consent');
      await repoA.setConsent(true);
      await repoA.saveDiet(profile);
      final saved = await userA.collection('private').doc('diet').get();
      expect(saved.exists, isTrue);
      log('AT1.3 allergy saved after consent');

      // AT1.2: the same email cannot register twice.
      try {
        await auth.createUserWithEmailAndPassword(email: emailA, password: password);
        fail('AT1.2 duplicate email was accepted');
      } on FirebaseAuthException catch (e) {
        expect(e.code, 'email-already-in-use');
        log('AT1.2 duplicate email rejected (${e.code})');
      }

      // BR3 / NF3: another signed-in user cannot read or change A's data.
      await auth.signOut();
      await auth.createUserWithEmailAndPassword(email: emailB, password: password);
      await expectDenied(() => userA.get(), "BR3 user B reads A's profile");
      await expectDenied(() => userA.collection('private').doc('diet').get(), "BR3 user B reads A's allergies");
      await expectDenied(
          () => userA.collection('private').doc('diet').set({'allergies': <Object>[]}), "BR3 user B overwrites A's allergies");
      await expectDenied(() => userA.collection('recipes').get(), "BR3 user B lists A's recipes");
      await auth.currentUser!.delete();
      await expectDenied(() => userA.get(), "NF3 signed-out read of A's profile");

      // AT1.5: right to erasure for health data (allergies, diet, meal log).
      await auth.signInWithEmailAndPassword(email: emailA, password: password);
      await userA.collection('meals').add({
        'title': 'Test meal',
        'calories': 450,
        'slot': 'dinner',
        'at': FieldValue.serverTimestamp(),
      });
      await repoA.deleteHealthData();
      final diet = await userA.collection('private').doc('diet').get();
      final meals = await userA.collection('meals').get();
      final user = await userA.get();
      expect(diet.exists, isFalse);
      expect(meals.docs, isEmpty);
      expect(user.data()?['healthConsent'], isFalse);
      log('AT1.5 health data erased: diet exists=${diet.exists}, meals=${meals.docs.length}, '
          'consent=${user.data()?['healthConsent']}');
    } finally {
      final current = auth.currentUser;
      if (current != null && current.uid != uidA) await current.delete();
      if (auth.currentUser?.uid != uidA) {
        await auth.signInWithEmailAndPassword(email: emailA, password: password);
      }
      await repoA.deleteEverything();
      await auth.currentUser?.delete();
      log('cleanup OK');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
