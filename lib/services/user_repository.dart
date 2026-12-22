// Firestore + Storage persistence for one signed-in user.
//
// Layout (mirrors the ER diagram, Appendix D):
//   users/{uid}                     name, email, consent, settings
//   users/{uid}/private/diet        diet profile + allergies (special category data, F1.4)
//   users/{uid}/recipes/{recipeId}  recipe JSON + saved, rating, timesCooked, lastOpenedAt
//   users/{uid}/meals/{mealId}      meal log entries
//   users/{uid}/sessions/{id}       finished cooking sessions with step timings
// Security rules restrict every path to its owner (BR3).

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/models.dart';

class UserDoc {
  const UserDoc({
    required this.name,
    required this.email,
    this.healthConsent = false,
    this.setupComplete = false,
    this.readAloud = true,
    this.voiceCommands = true,
    this.keepAwake = true,
  });

  final String name;
  final String email;
  final bool healthConsent;
  final bool setupComplete;
  final bool readAloud;
  final bool voiceCommands;
  final bool keepAwake;

  factory UserDoc.fromMap(Map<String, dynamic> m) {
    final s = Map<String, dynamic>.from((m['settings'] as Map?) ?? const {});
    return UserDoc(
      name: (m['name'] as String?) ?? '',
      email: (m['email'] as String?) ?? '',
      healthConsent: m['healthConsent'] == true,
      setupComplete: m['setupComplete'] == true,
      readAloud: s['readAloud'] as bool? ?? true,
      voiceCommands: s['voiceCommands'] as bool? ?? true,
      keepAwake: s['keepAwake'] as bool? ?? true,
    );
  }
}

class UserRepository {
  UserRepository(this.uid, {FirebaseFirestore? db, FirebaseStorage? storage})
      : _db = db ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance;

  final String uid;
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> get _user => _db.collection('users').doc(uid);
  DocumentReference<Map<String, dynamic>> get _diet => _user.collection('private').doc('diet');
  CollectionReference<Map<String, dynamic>> get _recipes => _user.collection('recipes');
  CollectionReference<Map<String, dynamic>> get _meals => _user.collection('meals');
  CollectionReference<Map<String, dynamic>> get _sessions => _user.collection('sessions');

  // ───────────────────────────── User ─────────────────────────────

  Future<void> createUser({required String name, required String email}) => _user.set({
        'name': name,
        'email': email,
        'healthConsent': false,
        'setupComplete': false,
        'createdAt': FieldValue.serverTimestamp(),
        'settings': {'readAloud': true, 'voiceCommands': true, 'keepAwake': true},
      }, SetOptions(merge: true));

  Stream<UserDoc?> watchUser() =>
      _user.snapshots().map((s) => s.exists ? UserDoc.fromMap(s.data()!) : null);

  Future<void> updateName(String name) => _user.update({'name': name});

  Future<void> setSetupComplete() => _user.set({'setupComplete': true}, SetOptions(merge: true));

  Future<void> setSetting(String key, bool value) => _user.set({
        'settings': {key: value},
      }, SetOptions(merge: true));

  /// Records explicit consent with a timestamp (UK GDPR Art. 9).
  Future<void> setConsent(bool value) async {
    await _user.set({
      'healthConsent': value,
      'consentUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (!value) await _diet.delete();
  }

  // ───────────────────────────── Diet profile ─────────────────────────────

  Stream<DietProfile?> watchDiet() => _diet.snapshots().map((s) {
        if (!s.exists) return null;
        try {
          return DietProfile.fromJson(s.data()!);
        } catch (_) {
          return null;
        }
      });

  Future<void> saveDiet(DietProfile p) => _diet.set({...p.toJson(), 'updatedAt': FieldValue.serverTimestamp()});

  /// Right to erasure for health data (AT1.5): allergies, diet and meal log.
  Future<void> deleteHealthData() async {
    await _diet.delete();
    await _deleteCollection(_meals);
    await _user.set({'healthConsent': false, 'consentUpdatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
  }

  // ───────────────────────────── Recipes ─────────────────────────────

  RecipeRecord _record(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return RecipeRecord(
      recipe: Recipe.fromJson(Map<String, dynamic>.from(m['recipe'] as Map)),
      saved: m['saved'] == true,
      savedAt: (m['savedAt'] as Timestamp?)?.toDate(),
      lastOpenedAt: (m['lastOpenedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      rating: (m['rating'] as num?)?.toInt() ?? 0,
      timesCooked: (m['timesCooked'] as num?)?.toInt() ?? 0,
    );
  }

  List<RecipeRecord> _records(QuerySnapshot<Map<String, dynamic>> q) {
    final out = <RecipeRecord>[];
    for (final d in q.docs) {
      try {
        out.add(_record(d));
      } catch (_) {
        // Skip documents written by an older app version.
      }
    }
    return out;
  }

  Stream<List<RecipeRecord>> watchSaved() => _recipes.where('saved', isEqualTo: true).snapshots().map((q) {
        final list = _records(q)..sort((a, b) => (b.savedAt ?? b.lastOpenedAt).compareTo(a.savedAt ?? a.lastOpenedAt));
        return list;
      });

  Stream<List<RecipeRecord>> watchHistory({int limit = 30}) =>
      _recipes.orderBy('lastOpenedAt', descending: true).limit(limit).snapshots().map(_records);

  Future<void> recordOpened(Recipe r) => _recipes.doc(r.id).set({
        'recipe': r.toJson(),
        'lastOpenedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> setSaved(Recipe r, bool saved) => _recipes.doc(r.id).set({
        'recipe': r.toJson(),
        'saved': saved,
        'savedAt': saved ? FieldValue.serverTimestamp() : null,
        'lastOpenedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> finishCooking(Recipe r, {required int rating, required bool save}) => _recipes.doc(r.id).set({
        'recipe': r.toJson(),
        if (rating > 0) 'rating': rating,
        'timesCooked': FieldValue.increment(1),
        if (save) 'saved': true,
        if (save) 'savedAt': FieldValue.serverTimestamp(),
        'lastOpenedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> updateRecipe(Recipe r) => _recipes.doc(r.id).set({'recipe': r.toJson()}, SetOptions(merge: true));

  Future<void> removeRecipe(String id) => _recipes.doc(id).delete();

  Future<void> clearHistory() async {
    // Not a `!=` query: Firestore skips documents that lack the field.
    final q = await _recipes.get();
    final batch = _db.batch();
    for (final d in q.docs) {
      if (d.data()['saved'] != true) batch.delete(d.reference);
    }
    await batch.commit();
  }

  // ───────────────────────────── Meals ─────────────────────────────

  Stream<List<MealLogEntry>> watchMeals({int days = 30}) => _meals
      .where('at', isGreaterThan: Timestamp.fromDate(DateTime.now().subtract(Duration(days: days))))
      .orderBy('at', descending: true)
      .snapshots()
      .map((q) => [
            for (final d in q.docs)
              MealLogEntry(
                id: d.id,
                title: d['title'] as String,
                calories: (d['calories'] as num).toInt(),
                at: (d['at'] as Timestamp).toDate(),
                slot: MealSlot.values.asNameMap()[d['slot']] ?? MealSlot.dinner,
                emoji: (d.data()['emoji'] as String?) ?? '🍽️',
                imageUrl: d.data()['imageUrl'] as String?,
                recipeId: d.data()['recipeId'] as String?,
              ),
          ]);

  Future<void> logMeal(Recipe r, MealSlot slot) => _meals.add({
        'title': r.title,
        'calories': r.nutrition.calories,
        'at': Timestamp.now(),
        'slot': slot.name,
        'emoji': r.emoji,
        'imageUrl': r.imageUrl,
        'recipeId': r.id,
      });

  Future<void> deleteMeal(String id) => _meals.doc(id).delete();

  // ───────────────────────────── Cooking sessions ─────────────────────────────

  Future<void> saveSession({
    required Recipe recipe,
    required DateTime startedAt,
    required List<int> stepSeconds,
  }) =>
      _sessions.add({
        'recipeId': recipe.id,
        'title': recipe.title,
        'startedAt': Timestamp.fromDate(startedAt),
        'finishedAt': FieldValue.serverTimestamp(),
        'stepTimers': [
          for (var i = 0; i < stepSeconds.length; i++) {'stepNo': i + 1, 'elapsedSec': stepSeconds[i]},
        ],
      });

  // ───────────────────────────── Storage ─────────────────────────────

  /// Uploads a food photo and returns its download URL.
  Future<String> uploadImage(Uint8List bytes, {required String name, String contentType = 'image/jpeg'}) async {
    final ref = _storage.ref('users/$uid/images/$name');
    await ref.putData(bytes, SettableMetadata(contentType: contentType, cacheControl: 'public, max-age=31536000'));
    return ref.getDownloadURL();
  }

  // ───────────────────────────── Account deletion ─────────────────────────────

  Future<void> deleteEverything() async {
    for (final c in [_recipes, _meals, _sessions, _user.collection('private')]) {
      await _deleteCollection(c);
    }
    try {
      final list = await _storage.ref('users/$uid/images').listAll();
      for (final item in list.items) {
        await item.delete();
      }
    } catch (_) {}
    await _user.delete();
  }

  Future<void> _deleteCollection(CollectionReference<Map<String, dynamic>> c) async {
    while (true) {
      final q = await c.limit(200).get();
      if (q.docs.isEmpty) return;
      final batch = _db.batch();
      for (final d in q.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }
}
