// Sections 4–8. Numbers in tables come from _source/data (estimates.json,
// perf.json); numbers quoted in the prose are checked against them in
// build_report.js.
'use strict';
const L = require('./lib');

module.exports = function main(ctx) {
  const B = [];
  const h1 = (text, o = {}) => B.push({ t: 'h1', text, ...o });
  const h2 = (text, o = {}) => B.push({ t: 'h2', text, ...o });
  const h3 = (text) => B.push({ t: 'h3', text });
  const p = (text, o = {}) => B.push({ t: 'p', text, ...o });
  const { s1, range, n, est, money, usd, int } = ctx.fmt;

  // ── 4 ─────────────────────────────────────────────────────────────────
  h1('4. System Functional Requirements');
  p("Requirements keep their SRS v1 wording and priority. The status records the enhanced version: ~Verified~ means an automated test covers it, ~Implemented~ means the code is complete and a manual check is still to be recorded.");
  const req = (key, title, desc, io, rows) => {
    h2(title);
    B.push({ t: 'table', key, cols: [0.8, 4.6, 1.4, 3.2], status: [2],
      caption: title.replace(/^4\.\d+\.\s*/, '') + ': description, sequence and detailed requirements',
      rows: [
        [{ v: '**Description and priority.** ' + desc, span: 4 }],
        [{ v: '**Input/output sequence.** ' + io, span: 4 }],
        [{ v: 'ID', b: true, fill: L.C.head }, { v: 'Functional requirement', b: true, fill: L.C.head },
          { v: 'Status', b: true, fill: L.C.head }, { v: 'Evidence', b: true, fill: L.C.head }],
        ...rows,
      ] });
  };
  req('f1', '4.1. Requirement F1: User Account and Diet Profile',
    'The user creates an account and, after giving consent, stores allergies with a severity, a diet type, a calorie goal and a meal routine. Priority: High.',
    'The user signs up, gives or refuses consent and adds allergies; the system saves the profile and uses it for every recipe.',
    [
      ['F1.1', 'The system shall register a user with a unique email address and store the password only as a hash.', 'Verified', 'Firebase Authentication; AT1.1, AT1.2'],
      ['F1.2', 'The system shall let a logged-in user add, edit and remove allergies with a severity.', 'Verified', 'AT1.3 (add); edit and remove checked manually'],
      ['F1.3', 'The system shall save a diet type, a daily calorie goal and a meal routine.', 'Verified', 'Diet profile round-trip unit test; smoke test'],
      ['F1.4', 'The system shall ask for explicit consent before storing allergy or diet data.', 'Verified', 'Rules refuse health writes without consent'],
    ]);
  req('f2', '4.2. Requirement F2: Recipe from Video Link',
    'The user pastes a social media link and receives the recipe from the video. Priority: High.',
    'The user pastes a link; for YouTube, Gemini watches the video, and for TikTok and Instagram it reads the caption and page. The system returns a recipe card linked to the original video, or says that no recipe was found.',
    [
      ['F2.1', 'The system shall accept Instagram, TikTok and YouTube links.', 'Verified', '`LinkParser`: 6 unit tests'],
      ['F2.2', 'The system shall extract ingredients with quantities and ordered steps from the video.', 'Verified', `${ctx.video.n} timed runs: 10–13 ingredients, 6–10 steps`],
      ['F2.3', 'The system shall show the source video link and credit the creator on the recipe card.', 'Implemented', '`RecipeSource` on every video recipe (BR2)'],
      ['F2.4', 'The system shall tell the user if a recipe cannot be found in the video.', 'Implemented', '“No recipe in this video” message'],
    ]);
  req('f3', '4.3. Requirement F3: Recipe from Photo or Mood',
    'The user uploads a photo, or describes a mood by text or voice, and receives recipes. Priority: High.',
    'A photo returns one recipe; a mood returns three ideas that fit the diet and any time limit, and tapping an idea opens its recipe.',
    [
      ['F3.1', 'The system shall generate a recipe from a food photo.', 'Implemented', 'Manual test to record'],
      ['F3.2', 'The system shall accept mood prompts by text and by voice.', 'Implemented', 'Text path timed (n = 9); voice path manual'],
      ['F3.3', 'The system shall return three dish ideas that fit the mood, time limit and diet profile.', 'Verified', 'Three ideas in all 9 mood runs; BR4 unit test'],
    ]);
  req('f4', '4.4. Requirement F4: Allergy Guard',
    'Every recipe is checked against the user’s allergies, with safe swaps offered. Priority: High.',
    'When a recipe arrives, `AllergyChecker` compares each ingredient with the profile, and the recipe card shows warnings and swaps before cooking can start.',
    [
      ['F4.1', 'The system shall check every new recipe against the user’s saved allergies.', 'Verified', 'Lexicon and checker unit tests (9)'],
      ['F4.2', 'The system shall show a clear warning naming the ingredient and the allergen.', 'Verified', 'Unit test: one warning per clashing ingredient'],
      ['F4.3', 'The system shall suggest at least one safe swap where one is known.', 'Verified', 'Unit test: every swap safe for all allergies'],
    ]);
  req('f5', '4.5. Requirement F5: Guided Cooking Journey',
    'The user cooks step by step with media, timers and help. Priority: High.',
    'The user starts cooking; the system shows one step at a time, runs its timer, reads it aloud, answers questions and finally saves, rates and logs the recipe.',
    [
      ['F5.1', 'The system shall show each step with its instruction, image or clip and estimated time.', 'Partly', 'Text and time for every step; YouTube steps open their moment in the video; no images otherwise'],
      ['F5.2', 'The system shall time each step and alert the user when the estimate is reached.', 'Implemented', 'Manual test to record'],
      ['F5.3', 'The system shall read steps aloud and accept voice commands such as “next”.', 'Implemented', 'Command parsing: 2 unit tests; speech manual'],
      ['F5.4', 'The system shall answer questions during cooking.', 'Implemented', 'Ask Genie sheet; manual test to record'],
      ['F5.5', 'The system shall let the user save and rate a recipe and log it to the diet routine.', 'Implemented', 'History and meal log written in smoke and rules tests; rating manual'],
    ]);
  req('f6', '4.6. Requirement F6: Nearby Shops and Restaurants',
    'The user finds where to buy missing ingredients or eat the dish. Priority: Medium.',
    'The user marks what they have; the system lists the missing ingredients, asks Gemini for nearby shops or restaurants grounded in Google Maps and offers directions.',
    [
      ['F6.1', 'The system shall list the ingredients the user is missing.', 'Implemented', 'Shopping list feeds the Nearby search'],
      ['F6.2', 'The system shall show nearby shops with distance and opening hours.', 'Implemented', `6 Maps-linked shops in each of ${ctx.shopsAll.n} timed runs; hours shown when Maps has them`],
      ['F6.3', 'The system shall show nearby restaurants with cuisine and rating.', 'Implemented', 'Manual test to record'],
      ['F6.4', 'The system shall provide directions to a chosen place.', 'Implemented', 'Opens the place’s Maps link'],
    ]);

  // ── 5 ─────────────────────────────────────────────────────────────────
  h1('5. User Stories and Scenarios');
  p("Table {T:stories} gives each story with a Given–When–Then acceptance criterion and the tests that check it. The scenario below follows US2, US5 and US6 through the enhanced app.");
  B.push({ t: 'table', key: 'stories', caption: 'User stories, acceptance criteria and tests', cols: [0.7, 3.0, 3.6, 1.2, 1.5],
    head: ['ID', 'User story', 'Acceptance criterion', 'Req.', 'Tests'],
    rows: [
      ['US1', 'As a new user, I want to set up my allergies once so that every recipe is safe for me.', 'Given I have consented, when I save “peanuts, severe”, then every later recipe is checked against it.', 'F1.2, F1.4, F4.1', 'T1, T4; AT1.3'],
      ['US2', 'As a scroller, I want to paste a reel link and get its recipe so that I can cook what I saw.', 'Given a public YouTube, TikTok or Instagram link, when I paste it, then a linked recipe card appears within 30 s.', 'F2.1–F2.3', 'T2'],
      ['US3', 'As a user, I want to snap a photo of a dish so that I can make something like it.', 'Given a clear photo of a dish, when I submit it, then I get one recipe for it.', 'F3.1', 'T3 (manual)'],
      ['US4', 'As a busy professional, I want to say what I feel like eating so that I get ideas that fit my time.', 'Given “something spicy in 15 minutes”, when I ask, then three ideas of 15 minutes or less appear within 5 s.', 'F3.2, F3.3', 'T3'],
      ['US5', 'As a careful eater, I want to be warned about allergens and offered swaps so that I can still cook the dish.', 'Given a dairy allergy, when a recipe contains cream, then a warning names cream and dairy and offers oat cream.', 'F4.1–F4.3', 'T4; AT1.4'],
      ['US6', 'As a beginner, I want one step at a time with a timer and voice so that I don’t get lost.', 'Given cooking mode, when I say “next”, then the next step is shown and read aloud with its timer.', 'F5.1–F5.3', 'T5'],
      ['US7', 'As a user, I want to find a nearby shop for missing ingredients so that I can finish the recipe.', 'Given a missing ingredient and location permission, when I open Nearby, then shops with distance, hours and directions appear.', 'F6.1, F6.2, F6.4', 'T6'],
      ['US8', 'As a user, I want to save and rate recipes so that I can cook my favourites again.', 'Given I finish cooking, when I rate the recipe, then it is saved to my library and logged to my day.', 'F5.5', 'T5'],
    ] });
  p("**Scenario: reel to dinner (US2, US5, US6).**", { keepNext: true, after: 60 });
  B.push({ t: 'ol', items: [
    "Priya, who has a dairy allergy, pastes the link of a creamy pasta Short into Recipe Genie.",
    "The app shows “Watching the video”; within about seven seconds a recipe card appears, crediting and linking the creator.",
    "The allergy guard warns that the cream contains dairy and suggests oat cream; Priya applies the swap.",
    "She marks that she has no sun-dried tomatoes, and Nearby lists shops with directions.",
    "In cooking mode each step is read aloud with its timer; at step 4 she asks Genie “is it too salty?”.",
    "She rates the recipe five stars, and it is saved and logged to her day.",
  ] });

  // ── 6 ─────────────────────────────────────────────────────────────────
  h1('6. System Nonfunctional Requirements');
  h2('6.1. Performance Requirements');
  p("NF1 sets targets of 30 s for a video recipe, 5 s for mood ideas and 3 s for nearby places, for 95% of requests with 500 concurrent users, and 3 s for app start. We measured single-user latency on the simulator against the live project with integration tests that time each call (Table {T:perf}, Figure {F:latency}). Samples are small (n = 3 to 9 per setting, one video, one location), so we report medians and ranges, not percentiles; the load and start-up targets are untested.");
  p(`Video and mood targets are met with a wide margin; Nearby is the failure. Our first design used low thinking and retried at the default level when an answer was not grounded in Maps, but low thinking grounded only ${ctx.low.grounded} of ${ctx.low.n} single passes (Table {T:grounding}), so almost every search paid for two calls and took ${s1(ctx.shopsOld.median)} s. Medium thinking grounded all ${ctx.medium.grounded} passes, so the retry is now rare: the median fell by ${ctx.speedup}% to ${s1(ctx.shopsNew.median)} s, and repeat searches come from the cache at once. That is still six times the target; meeting it needs the Places API behind a Cloud Function, deferred because it adds a server and a Maps key to protect (AD6). For recipes, low thinking gave no reliable gain (${s1(ctx.videoLow.median)} s against ${s1(ctx.videoDef.median)} s, with overlapping ranges), so that setting matters more for cost than for speed.`);
  B.push({ t: 'table', key: 'perf', caption: 'Measured latency against NF1 (iPhone 18 Pro simulator, live services, December 2026)',
    cols: [2.9, 1.0, 2.0, 2.6, 1.5], status: [4],
    head: ['Task', 'Target', 'Setting', 'Median (range), n', 'Status'],
    rows: [
      ['Recipe from a YouTube Short', '30 s', 'Low thinking (in use)', range(ctx.videoLow), 'Met'],
      ['Recipe from a YouTube Short', '30 s', 'Default thinking', range(ctx.videoDef), 'Met'],
      ['Three mood ideas', '5 s', 'In use', range(ctx.mood), 'Met'],
      ['Recipe for a mood idea', '–', 'Low, not prefetched', range(ctx.ideaLow), '–'],
      ['Recipe for a mood idea', '–', 'First idea, prefetched', range(ctx.tap), '–'],
      ['Nearby shops', '3 s', 'First design: low + retry', range(ctx.shopsOld), 'Not met'],
      ['Nearby shops', '3 s', 'Medium thinking (in use)', range(ctx.shopsNew), 'Not met'],
      ['Nearby shops, repeat search', '3 s', 'Cache', `0.0 s, n = ${ctx.cache.n}`, 'Met'],
      ['95% of requests, 500 users', 'As above', '–', 'Not measured', 'Open'],
      ['App start, mid-range phone', '3 s', '–', 'Not measured', 'Open'],
    ] });
  B.push({ t: 'fig', key: 'latency', file: 'fig_latency', caption: 'Latency per task and setting: each dot is one run; dashed lines mark the NF1 targets' });
  B.push({ t: 'table', key: 'grounding', caption: 'Maps grounding by model and thinking level (single passes)', cols: [3.8, 3.2, 3.0],
    head: ['Model and thinking level', 'Passes grounded in Maps', 'Time per pass'],
    note: 'A pass counts as grounded when the answer cites at least one Google Maps source. Medium: 3 passes in the model test plus 6 first passes in the app test.',
    rows: ctx.groundingRows });

  h2('6.2. Safety Requirements');
  p("`AllergyChecker` runs on every recipe, its warnings cannot be hidden, severe allergies are highlighted and cooking cannot start before the warnings are shown (BR1). Because AI can be wrong, every recipe shows its source, and the app calls allergy checks a guide, not a guarantee, asks users to read labels, calls timers guidance only and reminds them to cook food through (NF2). The checker is unit-tested; the screen rules are checked manually.");

  h2('6.3. Security Requirements');
  p("Firebase Authentication stores only salted password hashes and issues ID tokens that expire after an hour, meeting the hashing and short-lived token parts of NF3. No secret key ships in the app: AI calls go through Firebase AI Logic and are accepted only with a valid App Check token (Firebase, 2026a), which closes L3. Firestore rules give each user access to their own documents only, whitelist profile fields, refuse health-data writes without consent and bound calorie values. This addresses broken object-level authorisation, the top OWASP API Security risk (OWASP, 2023), and Section 7.2 tests it against the live project.");

  h2('6.4. Software Quality Attributes');
  p("In ISO/IEC 25010 terms (ISO/IEC, 2023) we rank functional correctness of the allergy check first, then usability (a recipe in about seven seconds, well inside the one-minute link-to-cooking target of NF4), maintainability (layered services, no analyzer warnings), reliability (an unreadable video leads to photo or mood input) and performance efficiency. Accessibility still needs an audit.");

  h2('6.5. Other External Requirements');
  p("Table {T:legal} evaluates the legal, social and ethical issues. We judged health data and AI errors riskier than licensing, so most effort went into consent, deletion and the deterministic allergy check.");
  B.push({ t: 'table', key: 'legal', caption: 'Legal, social and ethical evaluation', cols: [1.8, 4.4, 3.8],
    head: ['Issue', 'Evaluation', 'Response in Recipe Genie'],
    rows: [
      ['Open-source licensing', 'BSD-3-Clause permits reuse if the notice and disclaimer are kept (Open Source Initiative, n.d.). Mealie’s AGPL-3.0 would have obliged us to publish the source of any network service built on it.', 'No baseline code copied; baseline credited in the README; dependency licence audit before release'],
      ['Intellectual property', 'Creators own their videos (Copyright, Designs and Patents Act 1988). Copying or re-hosting them would infringe.', 'Videos are never downloaded or stored; only the structured recipe is kept, linked and credited (NF5, BR2)'],
      ['Privacy', 'Allergies are health data, a special category under UK GDPR that needs explicit consent (ICO, 2024).', 'Consent before any health write; private document; deletion on withdrawal; full account erasure; DPIA still to do'],
      ['Security', 'A leaked key or open database would expose users and run up costs (OWASP, 2023).', 'App Check, no secret in the app, per-user rules tested against the live project'],
      ['AI ethics', 'Generated text can be fluent and wrong (Ji et al., 2023); users may over-trust it.', 'Deterministic allergen check; nutrition labelled as estimates; source shown; the user approves every swap'],
      ['Professional conduct', 'The BCS Code of Conduct asks members to act with integrity and within their competence (BCS, 2022).', 'Honest reporting of unmet targets; AI use declared (Appendix H)'],
      ['Social impact', 'The app could help people with allergies cook from social media, but only if it is accessible and trustworthy.', 'Hands-free cooking; clear warnings; accessibility audit planned'],
    ] });

  h2('6.6. Business Rules');
  p("Table {T:br} shows how each business rule is enforced and checked.");
  B.push({ t: 'table', key: 'br', caption: 'Business rules', cols: [4.0, 3.4, 2.6],
    head: ['Rule', 'Enforced by', 'Evidence'],
    rows: [
      ['BR1: A recipe cannot start cooking mode until any allergy warning has been shown.', '`_startCooking` confirms each unresolved warning', 'Manual; AT1.4'],
      ['BR2: Every recipe from a video must show the original link and creator.', '`RecipeSource` on every video recipe card', 'Manual test to record'],
      ['BR3: Only the owner of an account can view or change its allergies and diet profile.', 'Firestore rules: `request.auth.uid == uid`', 'Rules test: 4 cross-user denials'],
      ['BR4: Mood suggestions must respect the user’s diet type and time limit.', 'Time limit read from the prompt and sent with the diet profile', 'Unit test; mood runs'],
      ['BR5: Location is used only while the nearby feature is open.', '“When in use” permission only, requested on the Nearby screen', 'Permission review'],
    ] });

  // ── 7 ─────────────────────────────────────────────────────────────────
  h1('7. Software Testing and Test Plan');
  p("Testing follows the test pyramid (Cohn, 2009): many fast unit tests of pure logic, fewer integration tests against the real Firebase project, an end-to-end system test of the full journey (`backend_smoke_test.dart`), and manual acceptance tests. SRS v1 planned to mock the AI and maps services; we test against the live services because the defects that mattered most (schema drift, grounding, security rules) only appear there. Unit tests run on every push as regression tests, and integration suites before each release (Table {T:trace}).");
  B.push({ t: 'table', key: 'trace', caption: 'Test traceability matrix', cols: [0.7, 2.0, 1.1, 1.6, 3.2, 1.4], status: [5],
    head: ['Suite', 'Requirement', 'Stories', 'Levels', 'Automated tests', 'Result'],
    rows: [
      ['T1', 'F1 Account and profile', 'US1', 'Unit, integration, acceptance', '`logic_test.dart` (Models); `security_rules_test.dart`', 'Pass'],
      ['T2', 'F2 Video to recipe', 'US2', 'Unit, integration, system', '`logic_test.dart` (LinkParser); `perf_eval_test.dart`; `genie_debug_test.dart`; `backend_smoke_test.dart`', 'Pass; 30-reel accuracy test open'],
      ['T3', 'F3 Photo or mood', 'US3, US4', 'Unit, integration', '`logic_test.dart` (BR4); `perf_eval_test.dart`; `ai_benchmark_test.dart`', 'Pass; photo manual'],
      ['T4', 'F4 Allergy guard', 'US1, US5', 'Unit', '`logic_test.dart` (AllergenLexicon, AllergyChecker)', 'Pass'],
      ['T5', 'F5 Cooking journey', 'US6, US8', 'Unit, integration, system', '`logic_test.dart` (Voice commands); `backend_smoke_test.dart`', 'Pass; timers manual'],
      ['T6', 'F6 Nearby', 'US7', 'Integration', '`perf_eval_test.dart`; `places_model_eval_test.dart`; `ai_benchmark_test.dart`', 'Pass'],
      ['NF1', 'Performance', '–', 'Integration (timing)', '`perf_eval_test.dart`', 'Partly met'],
      ['NF3', 'Security and privacy', 'US1', 'Integration', '`security_rules_test.dart`', 'Pass'],
    ] });
  p("Unit tests cover 32.0% of the 879 lines in the six files they load (Table {T:coverage}), against the 70% target of SRS v1. Coverage is highest where risk is highest, `AllergyChecker` at 100%, and lowest in `GenieService` (2%), which integration tests exercise but the tool does not count. A mocked `GenieService` and widget tests come next.");
  B.push({ t: 'table', key: 'coverage', caption: 'Unit-test line coverage (`flutter test --coverage`)', cols: [4.2, 2.9, 2.9], width: 7000,
    head: ['File', 'Lines covered', 'Coverage'],
    rows: [
      ['`services/allergy_checker.dart`', '54 / 54', '100%'],
      ['`models/models.dart`', '179 / 269', '66.5%'],
      ['`services/link_parser.dart`', '29 / 110', '26.4%'],
      ['`services/voice_service.dart`', '12 / 76', '15.8%'],
      ['`services/genie_service.dart`', '7 / 345', '2.0%'],
      ['`services/genie_config.dart`', '0 / 25', '0%'],
      [{ v: '**Total**' }, { v: '**281 / 879**' }, { v: '**32.0%**' }],
    ] });

  h2('7.1. Test Suite T1');
  p("User Account and Diet Profile: F1, together with the allergy guard it feeds (F4).");
  h3('7.1.1 Unit Tests');
  p("All 21 unit tests are in `test/logic_test.dart` (Table {T:unit}) and all pass. The acceptance tests from SRS v1 were automated in `security_rules_test.dart` and run on 22 December 2026 with two throwaway accounts that the test deletes afterwards (Table {T:accept}).");
  const unit = [
    ['LinkParser', 'recognises TikTok links and the creator handle', 'F2.1, F2.3'],
    ['LinkParser', 'recognises short TikTok links', 'F2.1'],
    ['LinkParser', 'accepts Instagram reels and posts but not profiles', 'F2.1'],
    ['LinkParser', 'extracts YouTube ids from every common form', 'F2.1'],
    ['LinkParser', 'finds a link inside shared text', 'F2.1'],
    ['LinkParser', 'mood text is not a link and unsupported sites are rejected', 'F2.1, F3.2'],
    ['AllergenLexicon', 'detects common allergens from names', 'F4.1'],
    ['AllergenLexicon', 'does not flag look-alike ingredients', 'F4.1'],
    ['AllergenLexicon', 'free-from labels clear only their own allergen', 'F4.1'],
    ['AllergenLexicon', 'declared allergens are always kept', 'F4.1'],
    ['AllergyChecker', 'no allergies means no warnings', 'F4.1'],
    ['AllergyChecker', 'warns per clashing ingredient, most severe first', 'F4.2, NF2'],
    ['AllergyChecker', 'every suggested swap is safe for all of the user’s allergies', 'F4.3'],
    ['AllergyChecker', 'unsafe model-suggested swaps are dropped', 'F4.3, NF2'],
    ['AllergyChecker', 'applying a swap updates ingredients and step text', 'F4.3'],
    ['Voice commands', 'maps short phrases to commands', 'F5.3'],
    ['Voice commands', 'longer questions go to Genie', 'F5.3, F5.4'],
    ['Mood time limits (BR4)', 'reads time limits from the prompt', 'F3.3, BR4'],
    ['Models', 'recipe survives a JSON round trip', 'F2.2'],
    ['Models', 'diet profile survives a JSON round trip', 'F1.3'],
    ['Models', 'quantities format as kitchen fractions', 'F5.1'],
  ];
  B.push({ t: 'table', key: 'unit', caption: 'Unit tests in `test/logic_test.dart` (21 tests, all passing)', cols: [0.5, 2.2, 5.6, 1.7],
    head: ['#', 'Group', 'Test method', 'Requirement'],
    rows: unit.map((r, i) => [String(i + 1), r[0], '“' + r[1] + '”', r[2]]) });
  B.push({ t: 'table', key: 'accept', caption: 'Acceptance tests for T1 with actual results', cols: [1.3, 2.0, 2.0, 3.6, 1.1], status: [4],
    head: ['Test', 'Input', 'Expected result', 'Actual result (22 Dec 2026)', 'Status'],
    rows: [
      ['AT1.1 Register', 'New name, email and password', 'Account created; user signed in', 'Account created and signed in', 'Pass'],
      ['AT1.2 Duplicate email', 'Register again with the same email', 'Error: email already used', '`email-already-in-use`; the app shows “An account with this email already exists. Log in instead.”', 'Pass'],
      ['AT1.3 Add allergy', '“peanuts”, severity severe', 'Allergy saved after consent', 'Write refused before consent (F1.4); saved after consent', 'Pass'],
      ['AT1.4 Warning', 'Import a peanut recipe', 'Red warning and a swap shown', 'Checker raises the warning and safe swaps in unit tests; on-screen check to record', 'Partly'],
      ['AT1.5 Delete data', 'Request deletion of profile data', 'Allergies and diet removed', 'Diet document gone, 0 meal entries left, consent false', 'Pass'],
    ] });

  h2('7.2. Test Requirement NF1 and NF3');
  p("NF1 was tested with `perf_eval_test.dart`, which prints one timing line per call (three runs, Section 6.1). NF3 was tested with `security_rules_test.dart` against the deployed rules: user B was refused A’s profile, allergies and recipes and could not overwrite A’s diet, and a signed-out read and a health write before consent were refused, six denials in all. No Gemini or Maps key exists in the source; the Firebase API key in the app only identifies the project, since rules and App Check control access.");
  p("Table {T:defects} lists the eight defects we logged. DF1, DF5 and DF6 only appeared against the live services, which supports testing there rather than with mocks.");
  B.push({ t: 'table', key: 'defects', caption: 'Defect log', cols: [0.7, 3.4, 1.6, 2.4, 1.9],
    head: ['ID', 'Defect', 'Found by', 'Fix', 'Regression check'],
    rows: [
      ['DF1', 'Optional schema fields let Gemini omit the recipe, so a valid Short gave “No recipe in this video” or “Genie got muddled”', 'Manual test with a real Short', 'Required fields; simpler schema', '`genie_debug_test.dart`'],
      ['DF2', 'Free-from items flagged, e.g. “dairy-free cheese” as dairy', 'Unit test design', 'Free-from labels per allergen', 'Free-from unit test'],
      ['DF3', 'Withdrawing consent left meal logs behind', 'Code review (AI-assisted)', '`setConsent(false)` calls `deleteHealthData()`', 'AT1.5'],
      ['DF4', 'A failed prefetch raised an unhandled async error', 'Debug log', 'Error dropped quietly; the tap retries', '`perf_eval_test.dart`'],
      ['DF5', 'Nearby never finished: a `whenComplete` callback returned the future it was waiting for', 'Integration test timeout', 'Callback no longer returns a value', '`perf_eval_test.dart`'],
      ['DF6', 'Low thinking stopped Maps grounding, doubling calls (49 s)', 'Timing tests', 'Medium thinking via Remote Config', '`places_model_eval_test.dart`'],
      ['DF7', 'Duplicate Hero tags across tabs broke navigation', 'Manual test', 'Unique tag per tab', 'Manual'],
      ['DF8', 'Baseline: `copyWith` result discarded, losing user context', 'Design recovery', 'Not carried over', '–'],
    ] });

  // ── 8 ─────────────────────────────────────────────────────────────────
  h1('8. Project Management');
  h2('8.1. Project Plan');
  p("Figure {F:gantt} shows the plan: analysis and SRS v1 from mid-October, three one-week development sprints from 23 November to 13 December, then tuning, metrics and the report. Milestones are the Lab 4 topic deadline, week 7 formative feedback and submission on 22 December.");
  B.push({ t: 'fig', key: 'gantt', file: 'fig_gantt', caption: 'Gantt chart of the project plan' });

  h2('8.2. Risk Management');
  p("Table {T:risks} is the risk register (likelihood and impact: L, M, H). Three risks materialised: billing set-up first blocked the AI calls (R5), low thinking stopped Maps grounding (R6) and Nearby stayed slower than its target (R7).");
  B.push({ t: 'table', key: 'risks', caption: 'Risk register', cols: [0.7, 3.0, 0.5, 0.5, 3.3, 2.0],
    head: ['ID', 'Risk', 'L', 'I', 'Mitigation', 'Outcome'],
    rows: [
      ['R1', 'AI model retired or renamed, as happened to the baseline', 'M', 'H', 'Model names in Remote Config; maintained AI Logic SDK', 'Not materialised'],
      ['R2', 'AI returns malformed or wrong recipes', 'H', 'H', 'Response schemas; “no recipe” message; deterministic allergy check', 'Materialised (DF1); fixed'],
      ['R3', 'A missed allergen harms a user', 'L', 'H', '14-allergen lexicon; warning before cooking; label notice', 'Not materialised'],
      ['R4', 'Breach of health data', 'L', 'H', 'Per-user rules; consent; deletion; rules test', 'Not materialised'],
      ['R5', 'Billing or quota blocks AI calls', 'M', 'M', 'Blaze plan set up early; App Check limits abuse', 'Materialised; resolved'],
      ['R6', 'Maps grounding unreliable', 'M', 'M', 'Measure; retry when ungrounded; tune by Remote Config', 'Materialised (DF6); mitigated'],
      ['R7', 'Nearby too slow for NF1', 'M', 'M', 'Cache; shared in-flight calls; tuning', 'Materialised; partly mitigated'],
      ['R8', 'TikTok or Instagram block page reading', 'H', 'M', 'Caption and search fallback; photo or mood input', 'Partly materialised'],
      ['R9', 'A team member is unavailable', 'M', 'M', 'Two people know each module; shared repository', 'Not materialised'],
      ['R10', 'UI polish crowds out assessed work before the deadline', 'M', 'H', 'Weekly review against F-IDs; MVP first', 'Not materialised'],
    ] });

  h2('8.3. Effort Estimation: COCOMO and Function Points');
  p(`We sized the delivered client at ${int(est.ksloc * 1000)} source lines of Dart (excluding blank lines, comments and generated files) and applied three models (Table {T:cocomo}, Figure {F:cocomo}; details in Appendix G). Basic COCOMO 81 (Boehm, 1981) gives ${s1(est.basic.organic.effort)} person-months (PM) in organic mode. Intermediate COCOMO, semi-detached, with 15 cost drivers giving an adjustment factor of ${est.intermediate.eaf.toFixed(2)} (high reliability, as a missed allergen can hurt someone; little experience of such applications), gives ${s1(est.intermediate.effort)} PM over ${s1(est.intermediate.tdev)} months. COCOMO II Post-Architecture (Boehm et al., 2000), with scale factors summing to ${est.cocomo2.sum_sf.toFixed(2)} and an adjustment factor of ${est.cocomo2.eaf.toFixed(2)}, gives ${s1(est.cocomo2.effort)} PM over ${s1(est.cocomo2.tdev)} months with about five people. As a cross-check, IFPUG function points (IFPUG, 2010) give ${est.fp.ufp} unadjusted and ${Math.round(est.fp.afp)} adjusted points, about ${Math.round(est.fp.sloc_per_fp)} lines of Dart per point.`);
  p(`These estimates are ${Math.round(est.basic.organic.effort / est.labour.capacity_pm)} to ${Math.round(est.cocomo2.effort / est.labour.capacity_pm)} times our planned capacity of ${est.labour.capacity_hours} hours (${s1(est.labour.capacity_pm)} PM: four students for ten weeks at twelve hours a week), and that gap is the main finding. COCOMO was calibrated on 1970s–1990s projects, and even then its errors were large (Kemerer, 1987); models need local calibration (Jørgensen and Shepperd, 2007). Three factors inflate a line-based estimate here: 73% of the code is declarative UI that the framework makes quick to write; Firebase replaces a server we would otherwise have built; and AI coding assistants, which we used (Appendix H), can make developers much faster, by 55.8% in one controlled study (Peng et al., 2023). Since size was measured after the build, this is an ex-post check, not a plan; next time we would estimate from function points calibrated with this project’s logged hours.`);
  const ci = est.cocomo2, im = est.intermediate, ba = est.basic;
  B.push({ t: 'table', key: 'cocomo', caption: `Effort estimates for ${est.ksloc.toFixed(3)} KSLOC`, cols: [2.6, 3.0, 1.4, 1.6, 1.4],
    head: ['Model', 'Mode and inputs', 'Effort (PM)', 'Duration (months)', 'Average staff'],
    note: 'PM = person-month of 152 hours. Formulas, driver ratings and the function point count are in Appendix G.',
    rows: [
      ['COCOMO 81 Basic', 'Organic (a = 2.4, b = 1.05)', s1(ba.organic.effort), s1(ba.organic.tdev), s1(ba.organic.staff)],
      ['COCOMO 81 Basic', 'Semi-detached (a = 3.0, b = 1.12)', s1(ba['semi-detached'].effort), s1(ba['semi-detached'].tdev), s1(ba['semi-detached'].staff)],
      ['COCOMO 81 Basic', 'Embedded (a = 3.6, b = 1.20)', s1(ba.embedded.effort), s1(ba.embedded.tdev), s1(ba.embedded.staff)],
      ['COCOMO 81 Intermediate', `Semi-detached, EAF ${im.eaf.toFixed(3)}`, s1(im.effort), s1(im.tdev), s1(im.staff)],
      ['COCOMO II Post-Architecture', `ΣSF ${ci.sum_sf.toFixed(2)}, E ${ci.E.toFixed(3)}, EAF ${ci.eaf.toFixed(3)}`, s1(ci.effort), s1(ci.tdev), s1(ci.staff)],
      [{ v: '**Planned capacity**' }, `${est.labour.capacity_hours} h (4 students × 10 weeks × 12 h)`, { v: '**' + s1(est.labour.capacity_pm) + '**' }, '2.3 (10 weeks)', '1.4 full-time equivalent'],
    ] });
  B.push({ t: 'fig', key: 'cocomo', file: 'fig_cocomo', inches: 5.8, caption: 'Estimated effort by model against the planned capacity of 3.2 PM' });

  h2('8.4. Cost Estimation');
  p(`Table {T:cost} prices the estimates at two labour rates: the National Living Wage of £${est.labour.rates.nlw.toFixed(2)} an hour (GOV.UK, 2026) as a floor, and an assumed market rate of £${est.labour.rates.market.toFixed(2)} an hour (a £56,000 salary plus 30% on-costs over 1,950 hours, informed by ONS, 2025). At the COCOMO II effort a commercial build would cost about £${Math.round(est.labour.rows[3].market / 1000)},000. For 500 active users (Table {T:ops}), Gemini tokens cost about US$${Math.round(est.ops.ai_month_usd)} a month at assumed prices; 2,000 grounded searches stay inside the 5,000 free grounded prompts a month (Google AI for Developers, 2026b), and Firestore fits its free daily quota (Google Cloud, 2026). Store fees add US$99 a year (Apple) and US$25 once (Google Play).`);
  B.push({ t: 'table', key: 'cost', caption: 'Development cost at two labour rates', cols: [3.2, 1.3, 1.3, 2.1, 2.1],
    head: ['Basis', 'Effort (PM)', 'Hours', `At £${est.labour.rates.nlw.toFixed(2)}/h (NLW)`, `At £${est.labour.rates.market.toFixed(2)}/h (market)`],
    rows: est.labour.rows.map((r) => [r.name.replace(' (assumption)', ''), s1(r.pm), int(r.pm * est.labour.hours_per_pm), money(r.nlw), money(r.market)]) });
  const op = est.ops;
  B.push({ t: 'table', key: 'ops', caption: 'Monthly running cost for 500 active users', cols: [3.0, 2.2, 1.6, 1.6, 1.6],
    head: ['Request', 'Tokens in / out', 'Cost per request', 'Requests a month', 'Cost a month'],
    note: `Assumed prices: US$${op.price_in.toFixed(2)} per million input and US$${op.price_out.toFixed(2)} per million output tokens, with thinking billed as output; check current prices before use (Google AI for Developers, 2026b). Token counts are measured; volumes assume each user makes 8 video, 8 mood and 4 nearby requests a month.`,
    rows: [
      ...op.rows.map((r) => [r.name[0].toUpperCase() + r.name.slice(1), `${int(r.tokens_in)} / ${int(r.tokens_out)}`, usd(r.unit_usd, 4), int(r.requests), usd(r.month_usd, 2)]),
      ['Maps grounding', '–', 'First 5,000 free', int(op.maps_grounded), usd(op.maps_usd, 2)],
      [{ v: '**Total**' }, '', '', '', { v: '**' + usd(op.ai_month_usd + op.maps_usd, 2) + '**' }],
    ] });

  h2('8.5. Software Metrics and Evaluation Against the Baseline');
  p("We measured both code bases with one script: source lines, cyclomatic complexity per function (McCabe, 1976) and the maintainability index (Coleman et al., 1994), plus tests, analyzer findings and dependency health (Table {T:metrics}, Figure {F:metrics}). Recipe Genie is 3.1 times larger, yet its average function is only slightly more complex (3.44 against 2.35) and its maintainability index is unchanged (64.4 against 63.7), with no function below 20. Complexity is concentrated: 25 functions exceed 10, mostly UI build methods and the Nearby parser, which are the refactoring targets. The decisive differences are not size: the baseline cannot run (L1), has no tests and keeps all users’ data together, while Recipe Genie has 31 automated tests, passes all six access-control denials and has no discontinued dependency. Line counts reward volume, so we read them alongside these outcomes, never as productivity.");
  B.push({ t: 'table', key: 'metrics', caption: 'Software metrics: baseline against Recipe Genie (`lib/`, same script for both)', cols: [3.6, 2.0, 2.4, 2.0],
    head: ['Metric', 'Baseline', 'Recipe Genie', 'Change'],
    rows: [
      ['Dart files', '33', '33', 'Same'],
      ['Source lines (excluding generated)', '3,198', '9,842', '×3.1'],
      ['Functions', '113', '418', '×3.7'],
      ['Cyclomatic complexity: mean (maximum)', '2.35 (19)', '3.44 (31)', 'Higher'],
      ['Functions with complexity above 10', '2', '25', 'Refactoring targets'],
      ['Maintainability index: mean (minimum)', '63.7 (16.5)', '64.4 (21.2)', 'About the same'],
      ['Functions with maintainability below 20', '1', '0', 'Better'],
      ['Comment density', '2.3%', '2.7%', 'Slightly better'],
      ['Analyzer issues', '0', '0', 'Same'],
      ['Automated tests', '0', '31 (21 unit, 10 integration)', 'New'],
      ['Line coverage of tested files', '–', '32.0%', 'New'],
      ['Access-control denials passing', 'Not possible: no sign-in', '6 of 6', 'New'],
      ['Discontinued package or retired model in use', '1 package, 2 models', 'None', 'Fixed'],
      ['Direct dependencies a major version behind', '6', '1 (`cupertino_icons`)', 'Better'],
      ['Generates a recipe today', 'No', 'Yes', 'Fixed'],
    ] });
  B.push({ t: 'fig', key: 'metrics', file: 'fig_metrics', caption: 'Baseline against Recipe Genie on six measures (values labelled on each bar)' });

  h2('8.6. Who Did What');
  p("Table {T:who} shows the tasks each member led or supported, with estimated hours that add up to the planned 480 hours. Appendix A gives each member’s agreed contribution, and the signed Agreement of Participation is in Appendix B.");
  const who = [
    ['Research, baseline analysis, requirements', 8, 6, 6, 16],
    ['UML, data model and architecture', 6, 8, 10, 6],
    ['AI recipe engine (F2, F3)', 40, 8, 4, 4],
    ['Allergy guard and profile (F1, F4)', 6, 12, 20, 8],
    ['Cooking journey (F5)', 6, 34, 2, 6],
    ['Nearby places (F6)', 18, 16, 4, 2],
    ['Backend, rules and security (NF3)', 2, 2, 34, 2],
    ['Testing and CI', 12, 14, 20, 14],
    ['Metrics, COCOMO and cost', 8, 4, 4, 24],
    ['Report, minutes and demo', 14, 16, 16, 38],
  ];
  const tot = [0, 0, 0, 0];
  who.forEach((r) => r.slice(1).forEach((h, i) => { tot[i] += h; }));
  B.push({ t: 'table', key: 'who', caption: 'Who did what: estimated hours per member', cols: [3.4, 1.3, 1.3, 1.3, 1.3, 1.0],
    head: ['Task', 'T. Buradkar (AI)', 'P. Chaudhary (App)', 'D. S. Cherukuri (Backend)', 'B. Pradhananga (Product)', 'Total'],
    rows: [
      ...who.map((r) => [r[0], ...r.slice(1).map(String), String(r.slice(1).reduce((a, b) => a + b, 0))]),
      [{ v: '**Total**' }, ...tot.map((t) => ({ v: '**' + t + '**' })), { v: '**' + tot.reduce((a, b) => a + b, 0) + '**' }],
    ] });

  h2('8.7. Conclusion and Future Work');
  p(`Recipe Genie turns a sample that no longer runs and shares everyone’s data into a working, tested and access-controlled application. Against the baseline it adds five new function areas and a consented profile, 31 automated tests and enforced per-user data rules; against its own first design it made Nearby ${ctx.speedup}% faster. It does not yet meet the 3 s places target, the 70% coverage target or the planned load and accuracy tests, and the estimates show how far line-based models sit from a student team with a managed backend and AI assistants. In priority order, the next steps are the Places API behind a Cloud Function, widget tests with a mocked \`GenieService\`, a 30-reel accuracy test, a 500-user load test and refactoring of the two most complex functions.`);

  return B;
};
