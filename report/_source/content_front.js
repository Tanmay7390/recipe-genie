// Cover, contents and sections 1–3.
'use strict';
const path = require('path');
const L = require('./lib');

const { AlignmentType, Paragraph, ImageRun, pngSize } = L;

function cover(ctx) {
  const logo = pngSize(path.join(ctx.figDir, 'uel_logo.png'));
  const lw = 250;
  const c = (text, o = {}) => L.para(text, { align: AlignmentType.CENTER, after: 80, ...o });
  return [
    new Paragraph({
      alignment: AlignmentType.CENTER, spacing: { before: 0, after: 360 },
      children: [new ImageRun({ type: 'png', data: logo.data,
        transformation: { width: lw, height: Math.round((lw * logo.h) / logo.w) },
        altText: { title: 'UEL logo', description: 'University of East London logo', name: 'uel_logo' } })],
    }),
    c('**SCHOOL OF ARCHITECTURE, COMPUTING & ENGINEERING**', { size: 26 }),
    c('Department of Computer Science and Digital Technologies – CDT', { size: 24 }),
    c('**CN7021 – Advanced Software Engineering**', { size: 26, after: 600 }),
    c('**Recipe Genie**', { size: 52, color: L.C.accent, after: 120 }),
    c('Re-engineering an open-source Flutter AI recipe generator into a safe, grounded cooking companion',
      { size: 28, color: L.C.ink, after: 600 }),
    c('**Group:** 1.G.B     **Seminar group:** 4', { size: 24, after: 200 }),
    c('**Students Name & ID:**', { size: 24 }),
    c('Tanmay Krishnarao BURADKAR – u2998455 (Group Leader)', { size: 23 }),
    c('Prabin CHAUDHARY – u2985321', { size: 23 }),
    c('Deepak Sai CHERUKURI – u2892044', { size: 23 }),
    c('Bikal PRADHANANGA – u2799640', { size: 23, after: 200 }),
    c('**Tutor:** Emmanuel Favour Iyahen', { size: 24 }),
    c('**Module Leader:** Dr Hisham AbouGrad', { size: 24 }),
    c('December 2026', { size: 24, after: 600 }),
    c(`Word count: ${ctx.wordCount.toLocaleString('en-GB')} (sections 1–8, excluding tables, figures, captions, references and appendices)`,
      { size: 19, color: L.C.muted }),
    c('Source code: https://github.com/Tanmay7390/recipe-genie', { size: 19, color: L.C.muted }),
  ];
}

module.exports = function front(ctx) {
  const B = [];
  const h1 = (text, o = {}) => B.push({ t: 'h1', text, ...o });
  const h2 = (text, o = {}) => B.push({ t: 'h2', text, ...o });
  const h3 = (text) => B.push({ t: 'h3', text });
  const p = (text, o = {}) => B.push({ t: 'p', text, ...o });

  B.push({ t: 'raw', make: cover });
  B.push({ t: 'pb' });
  B.push({ t: 'toc' });

  // ── 1 ─────────────────────────────────────────────────────────────────
  h1('1. Introduction', { newPage: true });
  h2('1.1. Purpose');
  p("This report documents Recipe Genie 1.0.0, our enhanced version of ~ai_recipe_generation~, an open-source Flutter sample by the Flutter team under the BSD-3-Clause licence (Flutter, 2024). It analyses the baseline, specifies the enhancement by updating our SRS v1 of November 2026, and presents the design, implementation, testing, planning, estimates and metrics that show the improvement. The scope is the iOS and Android client and its Firebase backend.");

  h2('1.2. Document Conventions');
  p("Identifiers follow SRS v1: F1–F6 functional requirements (sub-requirements F1.1 and so on), NF1–NF5 nonfunctional requirements, BR1–BR5 business rules, US1–US8 user stories, T1–T6 test suites and AT acceptance tests. We add L (baseline limitations), AD (architecture decisions), R (risks) and DF (defects). “Shall” marks a mandatory requirement, code is set in `monospace`, timings are medians with range and sample size n, and [[yellow]] text is for the group to complete.");

  h2('1.3. Intended Audience and Reading Suggestions');
  p("The report is written for the module tutor and assessors, and for developers who will maintain the code. Assessors can start with Section 2.1 and the evidence in Sections 6–8; developers with Sections 2.4–3 and Appendix D. Table {T:tasks} shows where each coursework task is answered.");
  B.push({ t: 'table', key: 'tasks', caption: 'Where each coursework task is addressed', cols: [3.2, 6.8],
    head: ['Coursework task', 'Sections'],
    rows: [
      ['Task 1 Project selection and evaluation', '2.1.1, 2.1.2 (Tables {T:select}, {T:limits}); 6.5 (licences)'],
      ['Task 2 Requirements analysis', '4 (F1–F6), 5 (stories and acceptance criteria), 6 (NF1–NF5, BR1–BR5)'],
      ['Task 3 Architecture and design', '2.4, 2.5.1, Appendix D (UML and data model)'],
      ['Task 4 Planning, risk and estimation', '8.1–8.4, Appendix G (COCOMO and function points)'],
      ['Task 5 Implementation and version control', '2.5.2 (Table {T:changes}, Figure {F:git})'],
      ['Task 6 Testing and validation', '7 (traceability, unit and acceptance tests, defects)'],
      ['Task 7 Continuous integration', '2.5.2 (Figure {F:ci})'],
      ['Task 8 Metrics and performance evaluation', '6.1, 8.5'],
      ['Task 9 Legal, social and ethical issues', '6.3, 6.5'],
      ['Task 10 Report, contributions and submission', 'This report; 8.6; Appendices A, B, F and H'],
    ] });

  h2('1.4. Product Scope');
  p("Three in four British adults now find food inspiration on social media (Food & Drink Technology, 2026), but a reel is a poor recipe: quantities are spoken quickly or not at all, steps are cut for pace and nothing warns about allergens. This matters, because 10.8% of US adults in a national survey had a convincing food allergy (Gupta et al., 2019). Recipe Genie turns a reel link, a food photo or a mood into a structured recipe, checks it against the user’s allergies before cooking, guides cooking hands-free and finds nearby shops for missing ingredients. Payments, delivery, social features and a web client are out of scope, and the app never stores creators’ videos.");

  h2('1.5. Requirements Reference Documents');
  p("Table {T:refdocs} lists the documents this report builds on.");
  B.push({ t: 'table', key: 'refdocs', caption: 'Reference documents', cols: [0.9, 5.6, 3.5],
    head: ['ID', 'Document', 'Used for'],
    rows: [
      ['RD1', 'CN7021 coursework brief 2026–27', 'Tasks 1–10, deliverables, marking'],
      ['RD2', 'CN7021 report template', 'Structure of this report'],
      ['RD3', 'Recipe Genie SRS v1, group submission, November 2026', 'Requirement, story and test IDs'],
      ['RD4', 'Baseline source: `flutter/samples`, `ai_recipe_generation`, commit `36b4e6e` (Flutter, 2024)', 'Baseline analysis (2.1)'],
      ['RD5', 'Firebase AI Logic documentation (Firebase, 2026a; 2026b)', 'AI and Maps integration'],
      ['RD6', 'UK GDPR guidance (ICO, 2024); OWASP API Security Top 10 (OWASP, 2023)', 'NF3 security and privacy'],
      ['RD7', 'Evidence folder `report/evidence`: test logs, timings, metrics, coverage', 'Sections 6–8'],
    ] });

  // ── 2 ─────────────────────────────────────────────────────────────────
  h1('2. Software Project Description, Methodology, and Methods');
  h2('2.1. Software Product Purpose, Functions, and Use Cases');
  h3('2.1.1. Selecting the open-source baseline');
  p("We compared three candidates against five criteria: a licence that allows modification, the same problem domain, a mobile stack the team knows, a code base small enough to analyse in a week, and room for substantive non-UI improvement (Table {T:select}). We chose ~ai_recipe_generation~, a Flutter app that generates recipes from a photo of ingredients with Google’s Gemini models and saves them to Cloud Firestore. Its BSD-3-Clause licence allows modification and redistribution if the copyright notice and disclaimer are kept (Open Source Initiative, n.d.).");
  B.push({ t: 'table', key: 'select', caption: 'Candidate open-source projects', cols: [2.6, 1.3, 1.8, 3.3, 1.0],
    head: ['Candidate', 'Licence', 'Stack', 'Assessment', 'Decision'],
    rows: [
      ['`flutter/samples` › `ai_recipe_generation` (Flutter team)', 'BSD-3-Clause', 'Flutter, Gemini, Firestore', 'Same domain and stack; about 3,200 lines; clear gaps in safety, security and testing', { v: '**Selected**', fill: L.C.met }],
      ['`ericwindmill/gemini_recipe_generation` (author’s standalone copy)', 'None stated', 'Flutter, Gemini', 'Same code, but without a licence we have no right to modify or share it', 'Rejected'],
      ['`mealie-recipes/mealie`', 'AGPL-3.0', 'Python, Vue; self-hosted', 'Mature recipe manager, but a web server in another stack; AGPL duties for network services', 'Rejected'],
    ] });

  h3('2.1.2. Analysis of the baseline');
  p("We analysed the baseline at commit `36b4e6e`, its last version before removal from the samples repository in November 2024, by design recovery (Chikofsky and Cross, 1990): reading the code, rebuilding its architecture (Figure {F:baseline}) and measuring it (Section 8.5). Table {T:limits} lists ten limitations; two make it unusable today. It no longer runs, because its ~gemini-pro-vision~ model was shut down on 12 July 2024 (Google AI for Developers, 2026a) and its AI package is discontinued (Firebase, 2026c). It is also unsafe for personal data: the API key is compiled into the app, there is no sign-in, and all users share one collection without security rules. Allergies are only prompt filters, so safety depends on the model obeying the prompt.");
  B.push({ t: 'fig', key: 'baseline', file: 'fig_baseline_architecture', inches: 5.6,
    caption: 'Recovered architecture of the baseline at commit `36b4e6e`, with the main issues marked' });
  B.push({ t: 'table', key: 'limits', caption: 'Limitations found in the baseline', cols: [0.7, 3.9, 2.9, 2.5],
    head: ['ID', 'Limitation', 'Consequence', 'Addressed by'],
    rows: [
      ['L1', 'Calls `gemini-pro-vision` and `gemini-pro`, both retired in 2024', 'No recipe can be generated', 'AD3; F2, F3'],
      ['L2', '`google_generative_ai` ^0.4.0 is discontinued; six direct dependencies a major version behind', 'No fixes or new models', '`firebase_ai` 5.3.0; no discontinued packages'],
      ['L3', 'Gemini API key passed with `--dart-define` and compiled into the app', 'Key can be extracted from the binary and abused', 'AD3: AI Logic with App Check'],
      ['L4', 'No authentication; one shared `recipes` collection; no rules file', 'Anyone can read, change or delete anyone’s data', 'Firebase Auth; per-user rules (BR3)'],
      ['L5', 'Allergies only as prompt filter chips; output never checked', 'A missed allergen reaches the user', 'AD5: `AllergyChecker` (F4)'],
      ['L6', 'JSON found by splitting text on code fences; every field read as a string', 'Empty or broken recipes when the format drifts', 'AD4: response schemas, typed models'],
      ['L7', '`addAdditionalPromptContext` discards the result of `copyWith`', 'User’s extra instructions silently lost', 'Rewritten (DF8)'],
      ['L8', 'Raw exception text shown to users', 'Confusing errors that expose internals', 'Typed `GenieException` messages (F2.4)'],
      ['L9', 'No tests and no CI', 'Regressions go unnoticed', '31 automated tests; GitHub Actions'],
      ['L10', 'Ingredient photo is the only input; no guided cooking or shopping help', 'Does not solve the reel-to-dinner problem', 'F2, F3.2, F5, F6'],
    ] });

  h3('2.1.3. Enhanced functions and use cases');
  p("Recipe Genie keeps the baseline’s idea, Gemini and Firestore in Flutter, and rebuilds every layer around six functions: an account with a consented diet profile (F1), recipes from video links (F2), from photos or moods (F3), an allergy guard (F4), guided cooking (F5) and nearby shops and restaurants (F6). Figure {F:context} shows the system context and Figure {F:usecase} the use cases (OMG, 2017). Every recipe use case ~includes~ the allergy check, so BR1 is designed in.");
  B.push({ t: 'fig', key: 'context', file: 'fig_context', inches: 5.4, caption: 'System context of Recipe Genie' });
  B.push({ t: 'fig', key: 'usecase', file: 'fig_usecase', caption: 'UML use case diagram: the user as primary actor, external services as secondary actors' });

  h2('2.2. User and Stakeholders');
  p("Users are the SRS v1 personas: scrollers who save reels, busy professionals, beginner cooks and careful eaters. People with severe allergies are the stakeholders most exposed to harm, which is why reliability is rated high in the estimates and the allergy check is deterministic (Table {T:stake}).");
  B.push({ t: 'table', key: 'stake', caption: 'Stakeholders and how the enhancement serves them', cols: [2.6, 3.0, 4.4],
    head: ['Stakeholder', 'Main interest', 'How Recipe Genie serves it'],
    rows: [
      ['Home cooks who find recipes on social media', 'A fast, accurate recipe from a link', 'Video to recipe in about 7 s (Section 6.1)'],
      ['People with food allergies', 'Warnings they can trust', 'Deterministic check, safe swaps, warning before cooking'],
      ['Video creators', 'Credit and traffic; no re-hosting', 'Link and creator on every recipe; videos never stored (NF5)'],
      ['Development team', 'Maintainable, testable code', 'Layered services, 31 automated tests, CI'],
      ['Tutor and module leader', 'Evidence of engineering practice', 'Logs, timings and metrics in the evidence folder'],
      ['Google and Firebase', 'Use within terms and quotas', 'App Check, limited-use tokens, caching'],
      ['Baseline authors', 'Licence respected', 'Baseline credited; no code copied'],
    ] });

  h2('2.3. Operating Environment');
  p("The client runs on iOS 16 or later and Android 6.0 (API 23) or later and is built with Flutter 3.47.9 and Dart 3.13.7. The backend is a Firebase project on the Blaze plan: Authentication, Cloud Firestore with offline persistence, Remote Config, App Check (App Attest on iOS, Play Integrity on Android) and Firebase AI Logic, which calls the Gemini models `gemini-4-hydrogen` and `gemini-3.5-flash-lite`. We developed and tested on macOS with Xcode 27.2 and an iPhone 18 Pro simulator.");

  h2('2.4. Software Architecture and Methodology');
  p("Following Chikofsky and Cross (1990), we reverse-engineered the baseline’s design and forward-engineered a new one. Its AI calls, data access and parsing depended on the retired models, the shared collection or fragile string handling, so we replaced these modules rather than patching them; no baseline code is carried over.");
  p("Recipe Genie uses a layered architecture in which dependencies point inwards (Martin, 2017): screens and widgets, an `AppState` that the screens observe, services, and plain models (Figure {F:arch}). Each service hides its provider behind a small interface, so the AI or maps provider can change without touching screens (NF4). Table {T:adr} records the main decisions as lightweight architecture decision records (Nygard, 2011), including where we departed from SRS v1.");
  B.push({ t: 'fig', key: 'arch', file: 'fig_architecture', caption: 'Layered architecture of Recipe Genie and the services it uses' });
  B.push({ t: 'table', key: 'adr', caption: 'Architecture decisions', cols: [0.7, 2.5, 2.4, 4.4],
    head: ['ID', 'Decision', 'Alternative considered', 'Reason and trade-off'],
    rows: [
      ['AD1', 'Keep Flutter and Dart for the client', 'React Native (SRS v1)', 'Same stack as the baseline; one code base for iOS and Android. SRS v1 revised accordingly.'],
      ['AD2', 'Firebase as backend-as-a-service', 'FastAPI and PostgreSQL server (SRS v1)', 'No server to build or run; rules enforce BR3 inside the database. Trade-off: vendor lock-in, and rules need their own tests.'],
      ['AD3', 'Firebase AI Logic with App Check', 'Key in the app (baseline); own proxy server', 'No secret in the app; model names in Remote Config. Trade-off: tied to Google’s models and quotas.'],
      ['AD4', 'Response schema on every AI call', 'Prompt-only JSON and string splitting (baseline)', 'Typed, validated output (fixes L6). Trade-off: optional fields need care (DF1).'],
      ['AD5', 'Deterministic allergen check after the model', 'Trust the model’s allergen list', 'Models can be fluent and wrong (Ji et al., 2023); rules can be tested. Trade-off: keyword lists need upkeep.'],
      ['AD6', 'Gemini grounding with Google Maps for Nearby', 'Places API behind a Cloud Function', 'No server and no Maps key; returns hours and map links (Firebase, 2026b). Trade-off: 18.8 s median against a 3 s target.'],
    ] });
  p("We kept Scrum from SRS v1 (Schwaber and Sutherland, 2020), with one-week sprints, a backlog of the user stories and a review at the end of each sprint. Spikes on the two riskiest items, reading videos and Maps grounding, came first.");

  h2('2.5. System Design and Implementation Constraints');
  p("Five constraints shaped the design: no secret key in the app; health data written only after explicit consent and deleted when consent is withdrawn (ICO, 2024); no stored videos (NF5); metered AI and Maps calls, so repeated work is cached; and a fixed deadline.");
  h3('2.5.1. System Design');
  p("Figure {F:class} shows the main classes; `AllergyChecker` depends only on models, so it is tested without Firebase. Figures {F:seqvideo} and {F:seqnearby} show the two most complex interactions. For YouTube the app sends the video URL to Gemini and fetches metadata in parallel; for TikTok and Instagram it first gets the caption and thumbnail, then lets Gemini read the page and search the web. Nearby results are cached per area and ingredient list, and identical requests in flight share one call. Appendix D gives the data model.");
  B.push({ t: 'fig', key: 'class', file: 'fig_class', caption: 'UML class diagram of the main models and services' });
  B.push({ t: 'fig', key: 'seqvideo', file: 'fig_seq_video', caption: 'UML sequence diagram: recipe from a video link (F2) with the allergy check (F4)' });
  B.push({ t: 'fig', key: 'seqnearby', file: 'fig_seq_nearby', caption: 'UML sequence diagram: nearby shops (F6) with cache, shared in-flight calls and the grounding retry' });

  h3('2.5.2. Implementation and System Development');
  p("Table {T:changes} lists the substantive, non-UI changes: new modules, an algorithm, integrations and performance mechanisms. Typed model classes replace the baseline’s string maps (~Replace Primitive with Object~ in Fowler, 2018), and model names and thinking levels moved into Remote Config, so tuning can ship without an app release. The metrics show refactoring still due: `NearbyScreen.build` (cyclomatic complexity 31) and `PlaceFinder._fetch` (28) need ~Extract Function~.");
  B.push({ t: 'table', key: 'changes', caption: 'Substantive technical changes (non-UI)', cols: [2.0, 1.5, 4.3, 2.2],
    head: ['Change', 'Type', 'What it does', 'Evidence'],
    rows: [
      ['`AllergenLexicon`, `AllergyChecker`', 'New module; algorithm', 'Detects the 14 UK allergens (Food Standards Agency, n.d.) by keyword, with look-alike exclusions such as butter beans and free-from labels; orders warnings by severity; offers 43 fallback swaps, each checked against all the user’s allergies', '9 unit tests; 100% line coverage'],
      ['`GenieService`', 'Integration', 'Gemini through Firebase AI Logic with response schemas and streaming; YouTube video read by URL; URL context and Google Search for TikTok and Instagram; mood ideas within diet and time limit (BR4)', 'Smoke and timing tests (6.1)'],
      ['`PlaceFinder`', 'Integration; performance', 'Maps-grounded shops and restaurants with hours and links; cache; shared in-flight calls; retry when an answer is not grounded', 'Nearby 62% faster; DF5 fixed'],
      ['`UserRepository` and Firestore rules', 'Integration; security', 'Per-user documents, field whitelist, consent-gated health writes, deletion on request', 'Rules test: 6 of 6 denials'],
      ['`GenieConfig` (Remote Config)', 'Maintainability; performance', 'Models and thinking levels tuned without a release', 'Thinking-level tests (Table {T:grounding})'],
      ['Mood-idea prefetch', 'Performance', 'Starts writing the first idea’s recipe while the user reads the list', 'Tap to recipe 0.5 s median'],
      ['`LinkParser`', 'Algorithm', 'Finds YouTube, TikTok and Instagram links in shared text; rejects profiles and other sites', '6 unit tests'],
      ['`VoiceService`', 'Integration', 'Speech recognition for moods and commands; text-to-speech for steps', '2 unit tests'],
      ['Tests and CI workflow', 'Process', '21 unit and 10 integration tests; analyzer and unit tests on every push', 'Section 7; Figure {F:ci}'],
    ] });
  p("Version control follows GitHub Flow (GitHub, 2026): `main` is always releasable, and work lands on short-lived branches (`test/integration-suites`, `ci/github-actions`, `docs/report`, `test/screenshots`) that merge through pull requests once CI passes (Figure {F:git}). The repository was published at the end of the project, so its commit dates do not reflect the sprint timeline.");
  B.push({ t: 'fig', key: 'git', file: 'fig_git', caption: 'Version control evidence: branch graph of `main`, merged pull requests and CI runs in the project repository' });
  p("Continuous integration runs on every push and pull request to `main` (Fowler, 2024): GitHub Actions installs Flutter 3.47.9, runs the analyzer and the 21 unit tests with coverage, and keeps the coverage report (Figure {F:ci}). The formatting check is advisory, because almost every file still differs from `dart format` output. Integration tests need a live project and an App Check debug token, so they run on a developer machine before release, keeping secrets out of the pipeline.");
  B.push({ t: 'fig', key: 'ci', file: 'fig_ci', caption: 'CI pipeline in `.github/workflows/ci.yml`; its runs and results are in Figure {F:git}' });

  h2('2.6. User Documentation');
  p("Onboarding explains consent and states that allergy checks are a guide, not a guarantee. The README covers set-up (Firebase project, App Check debug token, Remote Config) and tests, and `report/evidence` holds the logs behind every number here.");

  h2('2.7. Assumptions and Dependencies');
  p("We assume users have an internet-connected smartphone, allow location while Nearby is open and share public videos. The product depends on Firebase and Gemini, whose models are renamed often; model names in Remote Config limit the impact (risk R1). The app has 17 direct packages, none discontinued.");

  // ── 3 ─────────────────────────────────────────────────────────────────
  h1('3. External Interface Requirements');
  h2('3.1. User Interfaces');
  p("The interface uses Cupertino (iOS-style) widgets. It is not claimed as an enhancement, but it carries safety rules: allergy warnings appear above the ingredients in red with an icon and text; starting cooking with an unresolved warning opens a confirmation naming each ingredient and allergen, with a stronger alert for severe allergies (BR1); cooking mode uses large type and keeps the screen awake (Figures {F:ui} and {F:ui2}).");
  B.push({ t: 'shots', key: 'ui', caption: 'Main screens of Recipe Genie on an iPhone simulator, from a test account with a severe dairy allergy',
    shots: [['app_01_home', 'Home: paste a link, take a photo or describe a mood'], ['app_03_mood_ideas', 'Three ideas for a mood, within 20 minutes'],
      ['app_05_recipe_warning', 'Recipe card with an allergy warning and a swap'], ['app_06_cooking', 'Cooking mode: one step at a time, with a timer']] });
  B.push({ t: 'shots', key: 'ui2', caption: 'Further screens: video recipe, allergy profile, Nearby shops and a recipe card',
    shots: [['app_07_video_recipe', 'Recipe from a YouTube Short, credited to its creator'], ['app_02_allergies', 'Allergy profile with severity levels'],
      ['app_08_nearby', 'Nearby: shops with hours and directions'], ['app_04_recipe_top', 'Recipe card: time, calories, cost and macros']] });
  h2('3.2. Hardware Interfaces');
  p("The app uses the camera for photos (F3.1), the microphone for voice moods and commands (F3.2, F5.3), the speaker to read steps aloud and location, requested only while Nearby is open (BR5). No other hardware is needed.");
  h2('3.3. Software Interfaces');
  p("Table {T:sw} lists the external software the app talks to.");
  B.push({ t: 'table', key: 'sw', caption: 'Software interfaces', cols: [2.7, 3.0, 4.3],
    head: ['Interface', 'Purpose', 'Data exchanged'],
    rows: [
      ['Firebase Authentication', 'Sign-up and sign-in (F1.1)', 'Email and password; returns an ID token'],
      ['Cloud Firestore', 'Profile, recipes, history, meal log', 'Per-user documents under `users/{uid}`'],
      ['Firebase AI Logic › Gemini', 'Recipes, mood ideas, answers (F2–F5)', 'Prompt with video URL, photo or text; returns JSON matching a schema'],
      ['Grounding with Google Maps (via Gemini)', 'Nearby places (F6)', 'Location and ingredient names; returns places with Maps sources'],
      ['URL context and Google Search (via Gemini)', 'Reading TikTok and Instagram pages (F2)', 'Page URL and caption; returns recipe facts with sources'],
      ['Firebase Remote Config', 'Model names and thinking levels', 'Parameter values'],
      ['Firebase App Check', 'Proves requests come from the genuine app', 'Attestation token on each request'],
      ['Platform speech services', 'Voice input and read-aloud (F3.2, F5.3)', 'Audio in, text out; text in, speech out'],
      ['Maps app via `url_launcher`', 'Directions (F6.4)', 'Place link'],
    ] });
  h2('3.4. Communications Interfaces');
  p("All traffic uses HTTPS through the Firebase SDKs, and AI responses stream back so the recipe card fills as it arrives. Each AI request carries an App Check token and each database request the user’s ID token. Firestore keeps an offline cache, so saved recipes open without a connection.");

  return B;
};
