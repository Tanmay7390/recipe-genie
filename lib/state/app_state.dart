// Single app store, backed by Firebase Auth and live Firestore streams.
// Firestore's offline cache gives instant local writes and offline reads.

import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/allergy_checker.dart';
import '../services/genie_config.dart';
import '../services/genie_service.dart';
import '../services/place_finder.dart';
import '../services/user_repository.dart';
import '../services/voice_service.dart';

enum AppearanceMode {
  system('System'),
  light('Light'),
  dark('Dark');

  const AppearanceMode(this.label);
  final String label;
}

class AuthException implements Exception {
  const AuthException(this.message, {this.field});
  final String message;

  /// 'email' | 'password' | 'name' — lets the form highlight the field.
  final String? field;
  @override
  String toString() => message;
}

class AppState extends ChangeNotifier {
  AppState({
    required SharedPreferences prefs,
    required GenieConfig config,
    FirebaseAuth? auth,
  })  : _prefs = prefs, // ignore: prefer_initializing_formals
        _auth = auth ?? FirebaseAuth.instance,
        genie = GenieService(config),
        placeFinder = PlaceFinder(config) {
    appearance = AppearanceMode.values.asNameMap()[_prefs.getString('appearance')] ?? AppearanceMode.dark;
    _authSub = _auth.authStateChanges().listen(_onAuth);
  }

  final SharedPreferences _prefs;
  final FirebaseAuth _auth;
  final GenieService genie;
  final PlaceFinder placeFinder;
  final AllergyChecker allergyChecker = const AllergyChecker();
  final LocationService location = LocationService();
  final VoiceService voice = VoiceService();

  StreamSubscription<User?>? _authSub;
  final List<StreamSubscription<Object?>> _subs = [];

  UserRepository? repo;
  bool authResolved = false;
  UserAccount? user;
  UserDoc? userDoc;
  bool _creatingDoc = false;

  DietProfile profile = const DietProfile();
  List<RecipeRecord> saved = [];
  List<RecipeRecord> history = [];
  List<MealLogEntry> mealLog = [];
  bool libraryLoaded = false;

  List<RecipeIngredient> shoppingList = [];
  String? shoppingFor;

  AppearanceMode appearance = AppearanceMode.dark;

  bool get signedIn => user != null;
  bool get healthConsent => userDoc?.healthConsent ?? false;
  bool get setupComplete => userDoc?.setupComplete ?? false;
  bool get readAloud => userDoc?.readAloud ?? true;
  bool get voiceCommands => userDoc?.voiceCommands ?? true;
  bool get keepAwake => userDoc?.keepAwake ?? true;
  bool get emailVerified => _auth.currentUser?.emailVerified ?? false;

  // ───────────────────────────── Auth state ─────────────────────────────

  void _onAuth(User? u) {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _reset();

    if (u == null) {
      authResolved = true;
      notifyListeners();
      return;
    }

    final r = repo = UserRepository(u.uid);
    user = UserAccount(id: u.uid, name: u.displayName ?? '', email: u.email ?? '');
    authResolved = true;
    notifyListeners();

    _subs
      ..add(r.watchUser().listen((d) {
        if (d == null) {
          // First sign-in on a new account, or the write after sign-up hasn't landed.
          if (!_creatingDoc) {
            _creatingDoc = true;
            r.createUser(name: u.displayName ?? '', email: u.email ?? '').whenComplete(() => _creatingDoc = false);
          }
          return;
        }
        userDoc = d;
        if (d.name.isNotEmpty) user = UserAccount(id: u.uid, name: d.name, email: user!.email);
        notifyListeners();
      }, onError: _onStreamError))
      ..add(r.watchDiet().listen((p) {
        profile = p ?? const DietProfile();
        notifyListeners();
      }, onError: _onStreamError))
      ..add(r.watchSaved().listen((s) {
        saved = s;
        libraryLoaded = true;
        notifyListeners();
      }, onError: _onStreamError))
      ..add(r.watchHistory().listen((h) {
        history = h;
        notifyListeners();
      }, onError: _onStreamError))
      ..add(r.watchMeals().listen((m) {
        mealLog = m;
        notifyListeners();
      }, onError: _onStreamError));
  }

  void _onStreamError(Object e) => debugPrint('Firestore stream error: $e');

  void _reset() {
    repo = null;
    user = null;
    userDoc = null;
    profile = const DietProfile();
    saved = [];
    history = [];
    mealLog = [];
    libraryLoaded = false;
    shoppingList = [];
    shoppingFor = null;
  }

  // ───────────────────────────── Auth actions (F1.1) ─────────────────────────────

  static String? validateEmail(String email) {
    final e = email.trim();
    if (e.isEmpty) return 'Enter your email';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e)) return 'That email doesn\'t look right';
    return null;
  }

  static String? validatePassword(String p) {
    if (p.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[0-9]').hasMatch(p) && !RegExp(r'[^A-Za-z0-9]').hasMatch(p)) return 'Add a number or symbol';
    return null;
  }

  Future<void> register({required String name, required String email, required String password}) async {
    if (name.trim().isEmpty) throw const AuthException('Enter your name', field: 'name');
    final emailError = validateEmail(email);
    if (emailError != null) throw AuthException(emailError, field: 'email');
    final pwError = validatePassword(password);
    if (pwError != null) throw AuthException(pwError, field: 'password');
    try {
      // Firebase Auth stores only a salted, scrypt-hashed password (F1.1, NF3).
      final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      final u = cred.user!;
      await u.updateDisplayName(name.trim());
      await UserRepository(u.uid).createUser(name: name.trim(), email: email.trim().toLowerCase());
      user = UserAccount(id: u.uid, name: name.trim(), email: email.trim());
      notifyListeners();
      unawaited(u.sendEmailVerification().catchError((Object _) {}));
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    }
  }

  Future<void> login({required String email, required String password}) async {
    final emailError = validateEmail(email);
    if (emailError != null) throw AuthException(emailError, field: 'email');
    if (password.isEmpty) throw const AuthException('Enter your password', field: 'password');
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    final emailError = validateEmail(email);
    if (emailError != null) throw AuthException(emailError, field: 'email');
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    }
  }

  Future<void> resendVerification() async => _auth.currentUser?.sendEmailVerification();

  Future<void> logout() async {
    await voice.stopSpeaking();
    await _auth.signOut();
  }

  /// Deletes all of the user's data and their account (UK GDPR erasure).
  Future<void> deleteAccount(String password) async {
    final u = _auth.currentUser;
    if (u == null || repo == null) return;
    try {
      await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: password));
      for (final s in _subs) {
        await s.cancel();
      }
      _subs.clear();
      await repo!.deleteEverything();
      await u.delete();
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    }
  }

  AuthException _authError(FirebaseAuthException e) => switch (e.code) {
        'email-already-in-use' =>
          const AuthException('An account with this email already exists. Log in instead.', field: 'email'),
        'invalid-email' => const AuthException('That email doesn\'t look right', field: 'email'),
        'weak-password' => const AuthException('Choose a stronger password', field: 'password'),
        'user-not-found' || 'wrong-password' || 'invalid-credential' || 'INVALID_LOGIN_CREDENTIALS' =>
          const AuthException('Email or password is incorrect', field: 'password'),
        'user-disabled' => const AuthException('This account has been disabled'),
        'too-many-requests' => const AuthException('Too many attempts. Wait a moment and try again.'),
        'network-request-failed' => const AuthException('You\'re offline. Check your connection.'),
        'requires-recent-login' => const AuthException('Please log in again to continue.'),
        'operation-not-allowed' =>
          const AuthException('Email sign-in isn\'t enabled for this Firebase project yet.'),
        _ => AuthException(e.message ?? 'Something went wrong. Please try again.'),
      };

  Future<void> updateName(String name) async {
    if (name.trim().isEmpty) return;
    await _auth.currentUser?.updateDisplayName(name.trim());
    await repo?.updateName(name.trim());
  }

  // ───────────────────────────── Profile (F1.2–F1.4) ─────────────────────────────

  /// Withdrawing consent erases everything stored under it (UK GDPR Art. 7(3)).
  Future<void> setConsent(bool value) async {
    if (!value) return deleteHealthData();
    await repo?.setConsent(true);
  }

  Future<void> deleteHealthData() async {
    profile = const DietProfile();
    mealLog = [];
    notifyListeners();
    await repo?.deleteHealthData();
  }

  Future<void> completeSetup() async => repo?.setSetupComplete();

  /// Health data is only stored with explicit consent (F1.4).
  Future<void> updateProfile(DietProfile p) async {
    profile = p;
    notifyListeners();
    if (healthConsent) await repo?.saveDiet(p);
  }

  Future<void> upsertAllergy(Allergy a) {
    final list = [...profile.allergies.where((x) => x.allergen != a.allergen), a]
      ..sort((x, y) => x.allergen.index.compareTo(y.allergen.index));
    return updateProfile(profile.copyWith(allergies: list));
  }

  Future<void> removeAllergy(Allergen a) =>
      updateProfile(profile.copyWith(allergies: profile.allergies.where((x) => x.allergen != a).toList()));

  // ───────────────────────────── Library (F5.5) ─────────────────────────────

  RecipeRecord? savedFor(String id) {
    for (final s in saved) {
      if (s.recipe.id == id) return s;
    }
    return null;
  }

  bool isSaved(String id) => savedFor(id) != null;

  Future<void> toggleSave(Recipe r) async {
    final now = !isSaved(r.id);
    // Optimistic update so the heart responds instantly.
    if (now) {
      saved = [RecipeRecord(recipe: r, saved: true, savedAt: DateTime.now(), lastOpenedAt: DateTime.now()), ...saved];
    } else {
      saved = saved.where((s) => s.recipe.id != r.id).toList();
    }
    notifyListeners();
    await repo?.setSaved(r, now);
  }

  Future<void> addHistory(Recipe r) async => repo?.recordOpened(r);

  Future<void> updateRecipe(Recipe r) async => repo?.updateRecipe(r);

  Future<void> removeRecipe(String id) async {
    saved = saved.where((s) => s.recipe.id != id).toList();
    history = history.where((s) => s.recipe.id != id).toList();
    notifyListeners();
    await repo?.removeRecipe(id);
  }

  Future<void> clearHistory() async => repo?.clearHistory();

  Future<void> finishCooking(
    Recipe r, {
    required int rating,
    required bool save,
    required bool log,
    required DateTime startedAt,
    required List<int> stepSeconds,
  }) async {
    final rp = repo;
    if (rp == null) return;
    await Future.wait([
      rp.finishCooking(r, rating: rating, save: save),
      if (log) rp.logMeal(r, MealSlot.forTime(DateTime.now())),
      rp.saveSession(recipe: r, startedAt: startedAt, stepSeconds: stepSeconds),
    ]);
  }

  Future<String?> uploadPhoto(Uint8List bytes, String name) async => repo?.uploadImage(bytes, name: name);

  /// Optional generated hero image, stored with the recipe.
  Future<Recipe?> illustrate(Recipe r) async {
    if (r.imageUrl != null || repo == null) return null;
    final bytes = await genie.dishImage(r);
    if (bytes == null) return null;
    final url = await repo!.uploadImage(bytes, name: '${r.id}.png', contentType: 'image/png');
    final updated = r.copyWith(imageUrl: url);
    await repo!.updateRecipe(updated);
    return updated;
  }

  // ───────────────────────────── Meal log ─────────────────────────────

  Future<void> logMeal(Recipe r, {MealSlot? slot}) async =>
      repo?.logMeal(r, slot ?? MealSlot.forTime(DateTime.now()));

  Future<void> removeMeal(MealLogEntry e) async {
    mealLog = mealLog.where((m) => m.id != e.id).toList();
    notifyListeners();
    await repo?.deleteMeal(e.id);
  }

  List<MealLogEntry> mealsOn(DateTime day) =>
      mealLog.where((m) => m.at.year == day.year && m.at.month == day.month && m.at.day == day.day).toList();

  int caloriesOn(DateTime day) => mealsOn(day).fold(0, (s, m) => s + m.calories);

  // ───────────────────────────── Shopping list (F6.1) ─────────────────────────────

  void setShoppingList(String recipeTitle, List<RecipeIngredient> items) {
    shoppingFor = recipeTitle;
    shoppingList = items;
    notifyListeners();
  }

  void clearShoppingList() {
    shoppingFor = null;
    shoppingList = [];
    notifyListeners();
  }

  // ───────────────────────────── Settings ─────────────────────────────

  Future<void> setReadAloud(bool v) async => repo?.setSetting('readAloud', v);
  Future<void> setVoiceCommands(bool v) async => repo?.setSetting('voiceCommands', v);
  Future<void> setKeepAwake(bool v) async => repo?.setSetting('keepAwake', v);

  void setAppearance(AppearanceMode m) {
    appearance = m;
    _prefs.setString('appearance', m.name);
    notifyListeners();
  }

  // ───────────────────────────── Helpers ─────────────────────────────

  List<AllergyWarning> warningsFor(Recipe r) => allergyChecker.check(r, profile);

  @override
  void dispose() {
    _authSub?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    voice.dispose();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

extension AppStateContext on BuildContext {
  AppState get app => AppScope.of(this);
  AppState get appRead => AppScope.read(this);
}
