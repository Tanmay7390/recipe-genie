# Recipe Genie

An AI cooking companion for iOS and Android, built with Flutter and Cupertino widgets and backed by Firebase.

Give it a recipe reel, a food photo or a mood. It writes a recipe, checks it against your allergies, then talks you through cooking it hands-free.

## Features

| SRS | What the app does | Where |
| --- | --- | --- |
| F1 | Email sign-up/login, explicit consent for health data, allergies with severity, diet type, calorie goal, meal routine | `screens/onboarding`, `screens/profile` |
| F2 | Recipe from an Instagram Reel, TikTok or YouTube link. The creator is credited and linked; the video is never re-hosted. Says so when a video has no recipe | `services/link_parser.dart`, `services/genie_service.dart` |
| F3 | Recipe from a photo; mood by text or voice gives 3 ideas that respect diet and time | `screens/genie` |
| F4 | Every recipe is checked for allergens, with a red warning naming the ingredient and allergen, plus safe swaps | `services/allergy_checker.dart`, `screens/recipe` |
| F5 | Guided cooking: a timer per step, alerts, read-aloud, voice commands ("next", "back", "repeat", "start timer"), Ask Genie mid-cook, then rate, save and log the meal | `screens/cooking` |
| F6 | Nearby shops for missing ingredients and restaurants for a dish, with distance, hours and rating, plus directions | `screens/nearby`, `services/place_finder.dart` |

Business rules:

- **BR1**: the allergy warning must be acknowledged before cooking starts.
- **BR3**: data is owner-only, enforced by the Firestore and Storage rules.
- **BR4**: mood ideas are re-checked on the device for diet and time.
- **BR5**: location is read only while Nearby is open.

## Architecture

- **Firebase Auth**: email and password, with email verification.
- **Cloud Firestore**: data lives under `users/{uid}`, using these paths:
  - `private/diet`: health data, stored only with consent
  - `recipes/{id}`: history and saved recipes
  - `meals/{id}`
  - `sessions/{id}`
- **Cloud Storage**: `users/{uid}/images/` holds your food photos.
- **Firebase AI Logic (Gemini)**:
  - Recipe extraction uses structured JSON output.
  - YouTube videos are watched directly.
  - TikTok and Instagram use caption and thumbnail plus URL context and Google Search.
  - Places use Google Maps grounding.
  - No API key ships in the app.
- **App Check**: protects the Gemini calls. It uses App Attest on iOS and Play Integrity on Android.
- **Remote Config**: change Gemini model names without shipping an update.

## Setup

1. Install the tools:
   ```sh
   npm i -g firebase-tools
   dart pub global activate flutterfire_cli
   firebase login
   ```
2. Create a Firebase project, then connect the app. This replaces the placeholder `lib/firebase_options.dart`:
   ```sh
   flutterfire configure --platforms=ios,android
   ```
3. In the [Firebase console](https://console.firebase.google.com):
   - **Authentication**: enable Email/Password.
   - **Firestore Database**: create a database in production mode.
   - **Storage**: get started.
   - **AI Logic**: get started and choose the Gemini Developer API.
   - **App Check**:
     - Register the iOS app with App Attest and the Android app with Play Integrity.
     - For debug builds, run the app once. Copy the debug token it prints in the console and add it under App Check → Manage debug tokens.
     - Then enforce App Check for AI Logic.
4. Deploy the security rules:
   ```sh
   firebase use <project-id>
   firebase deploy --only firestore,storage
   ```
5. Run:
   ```sh
   flutter pub get
   flutter run
   ```

### Remote Config (optional)

| Key | Default | Use |
| --- | --- | --- |
| `genie_model` | `gemini-4-hydrogen` | Recipes from video and photo, Ask Genie |
| `genie_fast_model` | `gemini-3.5-flash-lite` | Mood ideas |
| `genie_places_model` | `gemini-4-hydrogen` | Google Maps grounded search |
| `genie_image_model` | *(empty, off)* | Dish pictures for photo-less recipes. Needs the Blaze plan |

## Tests

```sh
flutter test
flutter analyze
```

Unit tests cover the following:

- link parsing
- allergen detection and swap safety
- voice commands
- mood time limits
- model serialisation

## Known limits

- Instagram gives little public data about a reel, so Genie works from the caption and thumbnail. If that isn't enough it asks for a photo or a description instead.
- TikTok videos aren't watched frame by frame; only YouTube videos are.
- Nutrition, opening hours and shop stock are AI estimates and are labelled as such.
- The allergy guard combines the AI's declared allergens with a keyword check. It is a guide, not a guarantee.

## Credits

Recipe Genie started from an analysis of the Flutter team's open-source sample [`ai_recipe_generation`](https://github.com/flutter/samples/tree/36b4e6e6027d14c89e009212286c393877e90f3f/ai_recipe_generation) (BSD-3-Clause, © 2014 The Chromium Authors). No code from the sample is included. The architecture was redesigned, and every module was written for this project. The CN7021 report in `report/` explains how Recipe Genie improves on that sample.

Team (CN7021, group 1.G.B): Tanmay Krishnarao Buradkar (group leader), Prabin Chaudhary, Deepak Sai Cherukuri, Bikal Pradhananga.
