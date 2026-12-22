// Section 9 (references) and section 10 (appendices).
'use strict';
const L = require('./lib');

// UEL Harvard (Cite Them Right). `cite` = [name as cited in the text, year].
const REFS = [
  [['BCS', '2022'], 'BCS (2022) ~BCS Code of Conduct~. Swindon: BCS, The Chartered Institute for IT. Available at: https://www.bcs.org/membership-and-registrations/become-a-member/bcs-code-of-conduct/ (Accessed: 22 December 2026).'],
  [['Boehm', '1981'], 'Boehm, B.W. (1981) ~Software engineering economics~. Englewood Cliffs, NJ: Prentice-Hall.'],
  [['Boehm et al.', '2000'], 'Boehm, B.W. et al. (2000) ~Software cost estimation with COCOMO II~. Upper Saddle River, NJ: Prentice Hall.'],
  [['Chikofsky and Cross', '1990'], 'Chikofsky, E.J. and Cross, J.H. (1990) ‘Reverse engineering and design recovery: a taxonomy’, ~IEEE Software~, 7(1), pp. 13–17. doi: 10.1109/52.43044.'],
  [['Cohn', '2009'], 'Cohn, M. (2009) ~Succeeding with agile: software development using Scrum~. Upper Saddle River, NJ: Addison-Wesley.'],
  [['Coleman et al.', '1994'], 'Coleman, D., Ash, D., Lowther, B. and Oman, P. (1994) ‘Using metrics to evaluate software system maintainability’, ~Computer~, 27(8), pp. 44–49. doi: 10.1109/2.303623.'],
  [['Copyright, Designs and Patents Act', '1988'], '~Copyright, Designs and Patents Act 1988~, c. 48. Available at: https://www.legislation.gov.uk/ukpga/1988/48/contents (Accessed: 22 December 2026).'],
  [['Firebase', '2026a'], 'Firebase (2026a) ~Firebase AI Logic~. Available at: https://firebase.google.com/docs/ai-logic (Accessed: 22 December 2026).'],
  [['Firebase', '2026b'], 'Firebase (2026b) ~Grounding with Google Maps~. Available at: https://firebase.google.com/docs/ai-logic/grounding-google-maps (Accessed: 22 December 2026).'],
  [['Firebase', '2026c'], 'Firebase (2026c) ~Migrate to the Firebase AI Logic SDKs from the Google AI client SDKs~. Available at: https://firebase.google.com/docs/ai-logic/migrate-from-google-ai-client-sdks (Accessed: 22 December 2026).'],
  [['Flutter', '2024'], 'Flutter (2024) ~ai_recipe_generation~ [Source code], flutter/samples, commit 36b4e6e. Available at: https://github.com/flutter/samples/tree/36b4e6e6027d14c89e009212286c393877e90f3f/ai_recipe_generation (Accessed: 22 December 2026).'],
  [['Food & Drink Technology', '2026'], 'Food & Drink Technology (2026) ~Three in four Brits now get food inspiration from social media~. Available at: https://www.foodanddrinktechnology.com/news/69057/three-in-four-brits-now-get-food-inspiration-from-social-media/ (Accessed: 23 November 2026).'],
  [['Food Standards Agency', 'n.d.'], 'Food Standards Agency (n.d.) ~Allergen guidance for food businesses~. Available at: https://www.food.gov.uk/business-guidance/allergen-guidance-for-food-businesses (Accessed: 22 December 2026).'],
  [['Fowler', '2018'], 'Fowler, M. (2018) ~Refactoring: improving the design of existing code~. 2nd edn. Boston, MA: Addison-Wesley.'],
  [['Fowler', '2024'], 'Fowler, M. (2024) ~Continuous integration~. Available at: https://martinfowler.com/articles/continuousIntegration.html (Accessed: 22 December 2026).'],
  [['GitHub', '2026'], 'GitHub (2026) ~GitHub flow~. Available at: https://docs.github.com/en/get-started/using-github/github-flow (Accessed: 22 December 2026).'],
  [['Google AI for Developers', '2026a'], 'Google AI for Developers (2026a) ~Gemini API release notes~. Available at: https://ai.google.dev/gemini-api/docs/changelog (Accessed: 22 December 2026).'],
  [['Google AI for Developers', '2026b'], 'Google AI for Developers (2026b) ~Gemini Developer API pricing~. Available at: https://ai.google.dev/gemini-api/docs/pricing (Accessed: 22 December 2026).'],
  [['Google Cloud', '2026'], 'Google Cloud (2026) ~Firestore pricing~. Available at: https://cloud.google.com/firestore/pricing (Accessed: 22 December 2026).'],
  [['GOV.UK', '2026'], 'GOV.UK (2026) ~National Minimum Wage and National Living Wage rates~. Available at: https://www.gov.uk/national-minimum-wage-rates (Accessed: 22 December 2026).'],
  [['Gupta et al.', '2019'], 'Gupta, R.S. et al. (2019) ‘Prevalence and severity of food allergies among US adults’, ~JAMA Network Open~, 2(1), e185630. doi: 10.1001/jamanetworkopen.2018.5630.'],
  [['IFPUG', '2010'], 'IFPUG (2010) ~Function point counting practices manual~. Release 4.3.1. Princeton Junction, NJ: International Function Point Users Group.'],
  [['ICO', '2024'], 'Information Commissioner’s Office (ICO) (2024) ~Guide to the UK General Data Protection Regulation (UK GDPR)~. Available at: https://ico.org.uk (Accessed: 23 November 2026).'],
  [['ISO/IEC', '2023'], 'ISO/IEC (2023) ~ISO/IEC 25010:2023 Systems and software engineering – Systems and software Quality Requirements and Evaluation (SQuaRE) – Product quality model~. Geneva: International Organization for Standardization.'],
  [['Ji et al.', '2023'], 'Ji, Z. et al. (2023) ‘Survey of hallucination in natural language generation’, ~ACM Computing Surveys~, 55(12), Article 248, pp. 1–38. doi: 10.1145/3571730.'],
  [['Jørgensen and Shepperd', '2007'], 'Jørgensen, M. and Shepperd, M. (2007) ‘A systematic review of software development cost estimation studies’, ~IEEE Transactions on Software Engineering~, 33(1), pp. 33–53. doi: 10.1109/TSE.2007.256943.'],
  [['Kemerer', '1987'], 'Kemerer, C.F. (1987) ‘An empirical validation of software cost estimation models’, ~Communications of the ACM~, 30(5), pp. 416–429. doi: 10.1145/22899.22906.'],
  [['Martin', '2017'], 'Martin, R.C. (2017) ~Clean architecture: a craftsman’s guide to software structure and design~. Boston: Prentice Hall.'],
  [['McCabe', '1976'], 'McCabe, T.J. (1976) ‘A complexity measure’, ~IEEE Transactions on Software Engineering~, SE-2(4), pp. 308–320. doi: 10.1109/TSE.1976.233837.'],
  [['Nygard', '2011'], 'Nygard, M. (2011) ~Documenting architecture decisions~. Available at: https://www.cognitect.com/blog/2011/11/15/documenting-architecture-decisions (Accessed: 22 December 2026).'],
  [['OMG', '2017'], 'Object Management Group (OMG) (2017) ~OMG Unified Modeling Language (UML), version 2.5.1~. Available at: https://www.omg.org/spec/UML/2.5.1 (Accessed: 23 November 2026).'],
  [['ONS', '2025'], 'Office for National Statistics (ONS) (2025) ~Employee earnings in the UK: 2025~. Available at: https://www.ons.gov.uk/employmentandlabourmarket/peopleinwork/earningsandworkinghours/bulletins/employeeearningsintheuk/2025 (Accessed: 22 December 2026).'],
  [['Open Source Initiative', 'n.d.'], 'Open Source Initiative (n.d.) ~The 3-Clause BSD License~. Available at: https://opensource.org/license/bsd-3-clause (Accessed: 22 December 2026).'],
  [['OWASP', '2023'], 'OWASP (2023) ~OWASP API Security Top 10 2023~. Available at: https://owasp.org/API-Security/ (Accessed: 23 November 2026).'],
  [['Peng et al.', '2023'], 'Peng, S., Kalliamvakou, E., Cihon, P. and Demirer, M. (2023) ‘The impact of AI on developer productivity: evidence from GitHub Copilot’, ~arXiv~. doi: 10.48550/arXiv.2302.06590.'],
  [['Schwaber and Sutherland', '2020'], 'Schwaber, K. and Sutherland, J. (2020) ~The Scrum guide~. Available at: https://scrumguides.org (Accessed: 23 November 2026).'],
];

const DRIVER_NAMES = {
  RELY: 'Required reliability', DATA: 'Database size', CPLX: 'Product complexity', TIME: 'Execution time constraint',
  STOR: 'Main storage constraint', VIRT: 'Virtual machine volatility', TURN: 'Computer turnaround time',
  ACAP: 'Analyst capability', AEXP: 'Applications experience', PCAP: 'Programmer capability',
  VEXP: 'Virtual machine experience', LEXP: 'Language experience', MODP: 'Modern programming practices',
  TOOL: 'Use of software tools', SCED: 'Required schedule', RUSE: 'Developed for reuse',
  DOCU: 'Documentation match to life-cycle needs', PVOL: 'Platform volatility', PCON: 'Personnel continuity',
  APEX: 'Applications experience', PLEX: 'Platform experience', LTEX: 'Language and tool experience',
  SITE: 'Multisite development', PREC: 'Precedentedness', FLEX: 'Development flexibility',
  RESL: 'Architecture and risk resolution', TEAM: 'Team cohesion', PMAT: 'Process maturity',
};

module.exports = function back(ctx) {
  const B = [];
  const h1 = (text, o = {}) => B.push({ t: 'h1', text, ...o });
  const h2 = (text, o = {}) => B.push({ t: 'h2', text, ...o });
  const p = (text, o = {}) => B.push({ t: 'p', text, ...o });
  const est = ctx.est;

  // ── 9 ─────────────────────────────────────────────────────────────────
  h1('9. References', { newPage: true });
  const refs = [...REFS].sort((a, b) => L.plain(a[1]).localeCompare(L.plain(b[1]), 'en-GB'));
  for (const [cite, text] of refs) B.push({ t: 'ref', text, cite });

  // ── 10 ────────────────────────────────────────────────────────────────
  h1('10. Appendices', { newPage: true });
  h2('10.1. Appendix A: Contributions Table');
  p("Each member contributed equally to the project and the report, as agreed and signed below.");
  B.push({ t: 'table', key: 'contrib', caption: 'Contributions table', cols: [2.3, 1.5, 3.2, 1.3, 0.9, 1.3],
    head: ['Member and student ID', 'Role', 'Main contributions', 'Report sections', '%', 'Signature'],
    rows: [
      ['Tanmay Krishnarao BURADKAR, u2998455 (Group Leader)', 'AI engineer', 'AI recipe engine (F2, F3), Nearby (F6), performance tuning (NF1)', '2.5, 6.1', '25', ''],
      ['Prabin CHAUDHARY, u2985321', 'App developer', 'Cooking journey (F5), screens, voice, accessibility', '3, 4, 5', '25', ''],
      ['Deepak Sai CHERUKURI, u2892044', 'Backend and security', 'Firebase, security rules, allergy guard and profile (F1, F4), CI', '2.4, 6.3, 7', '25', ''],
      ['Bikal PRADHANANGA, u2799640', 'Product and project manager', 'Baseline analysis, requirements, risks, metrics, COCOMO and cost, editing', '1, 2.1, 8', '25', ''],
    ] });

  h2('10.2. Appendix B: Agreement of Participation', { newPage: true });
  p('**Agreement of Participation – Group Assignment CN7021**', { size: 26, after: 160 });
  p('Please complete this agreement and keep a copy for each member of your group. The original of this agreement goes to your tutor, and the Electronic copy goes in your assignment.');
  p('We agree to work as a group of four to complete the coursework for CN7021 and understand that the grade awarded will be the grade allocated to us individually as a result of our group work.');
  B.push({ t: 'table', key: 'agreement', caption: 'Agreement of Participation: group members', cols: [2.0, 5.0, 3.0],
    head: ['Student ID.', 'Name in capital letters and Email Address', 'Signature'],
    rows: [[{v: ['u2998455', '']}, {v: ['TANMAY KRISHNARAO BURADKAR', 'u2998455@uel.ac.uk']}, {v: ['', '']}], [{v: ['u2985321', '']}, {v: ['PRABIN CHAUDHARY', 'u2985321@uel.ac.uk']}, {v: ['', '']}], [{v: ['u2892044', '']}, {v: ['DEEPAK SAI CHERUKURI', 'u2892044@uel.ac.uk']}, {v: ['', '']}], [{v: ['u2799640', '']}, {v: ['BIKAL PRADHANANGA', 'u2799640@uel.ac.uk']}, {v: ['', '']}]] });
  p('**Note:** Students should form their groups (a group of 4) within the SAME Tutorial / Practical.');
  p('Tutorial / Practical Number: [[ ]]');
  p("Tutor's Name: [[ ]]");
  p('Date of agreement: [[ ]]');
  B.push({ t: 'ph', key: 'agreementscan', height: 1.6, caption: 'Signed Agreement of Participation [[insert scan of the signed original]]',
    items: ['Scan or photo of the signed form (the original goes to the tutor)'] });

  h2('10.3. Appendix C: Glossary');
  B.push({ t: 'table', key: 'glossary', caption: 'Glossary', cols: [2.4, 7.6],
    head: ['Term', 'Definition'],
    rows: [
      ['Allergy guard', 'The feature that checks every recipe against the user’s allergies and offers safe swaps (F4)'],
      ['API', 'Application programming interface: how software components exchange data'],
      ['App Check', 'Firebase service that attests that a request comes from the genuine app on a genuine device'],
      ['BaaS', 'Backend-as-a-service: a hosted backend, such as Firebase, used instead of a self-built server'],
      ['CI', 'Continuous integration: building and testing every change automatically'],
      ['COCOMO', 'Constructive Cost Model: estimates effort and duration from size (Boehm, 1981; Boehm et al., 2000)'],
      ['Cyclomatic complexity (CC)', 'Number of independent paths through a function (McCabe, 1976)'],
      ['EAF', 'Effort adjustment factor: the product of the COCOMO cost-driver multipliers'],
      ['Function point (FP)', 'Size measure based on a system’s inputs, outputs, inquiries and files (IFPUG, 2010)'],
      ['Grounding', 'Making a model base its answer on retrieved sources, here Google Maps or web pages'],
      ['JWT', 'JSON Web Token: a signed token proving that a user is signed in; Firebase ID tokens are JWTs'],
      ['KSLOC', 'Thousand source lines of code'],
      ['LLM', 'Large language model: AI that turns prompts into text or structured data'],
      ['Maintainability index (MI)', 'Composite of complexity, size and vocabulary that predicts ease of maintenance (Coleman et al., 1994)'],
      ['MVP', 'Minimum viable product: the first usable version'],
      ['PM', 'Person-month, here 152 working hours'],
      ['Reel', 'A short vertical video on Instagram, TikTok or YouTube Shorts'],
      ['Remote Config', 'Firebase service for changing app parameters without releasing a new version'],
      ['Response schema', 'A JSON schema that constrains the structure of a model’s output'],
      ['Security rules', 'Firestore’s server-side language for access control and data validation'],
      ['Thinking level', 'Gemini setting that controls how much the model reasons before answering'],
      ['UML', 'Unified Modeling Language: standard notation for software diagrams (OMG, 2017)'],
      ['Vision model', 'AI model that interprets images and video'],
    ] });

  h2('10.4. Appendix D: Analysis and Design Models');
  p('Figure {F:data} shows the Firestore data model and Table {T:paths} the access rule for each path. The use case diagram is in Section 2.1.3, the architecture in Section 2.4, and the class and sequence diagrams in Section 2.5.1.');
  B.push({ t: 'fig', landscape: true, key: 'data', file: 'fig_datamodel', caption: 'Firestore data model (one document tree per user)' });
  B.push({ t: 'table', key: 'paths', caption: 'Firestore paths and security rules', cols: [2.8, 4.0, 3.2],
    head: ['Path', 'Contents', 'Rule'],
    rows: [
      ['`users/{uid}`', 'Name, email, health consent and its date, set-up flag, settings, timestamps', 'Owner only; only whitelisted fields may be written'],
      ['`users/{uid}/private/diet`', 'Allergies with severity, diet type, calorie goal, meal routine', 'Owner only; writes need health consent'],
      ['`users/{uid}/meals/{id}`', 'Meal log entries', 'Owner only; needs consent; calories an integer from 0 to 19,999'],
      ['`users/{uid}/recipes/{id}`', 'Saved recipes and history', 'Owner only'],
      ['`users/{uid}/sessions/{id}`', 'Cooking sessions', 'Owner only'],
      ['Any other path', '–', 'Denied'],
    ] });

  h2('10.5. Appendix E: To Do List');
  p('Actions that remain before submission and for the next release.');
  const todo = [
    'Rewrite each section in your own words, then rebuild to update the word count (UEL GenAI rules 1 and 3)',
    'Add the tutor’s name, seminar group and tutorial number (cover and Appendix B)',
    'Add screenshots of the repository (Figure {F:git}) and a passing CI run (Figure {F:ci})',
    'Add the app screenshots (Figure {F:ui})',
    'Sign the Agreement of Participation, insert the scan in Appendix B and give the original to the tutor',
    'Attach dated and signed meeting minutes (Appendix I)',
    'Submit the individual tutorials file (10 tutorials, Word)',
    'Record the manual tests: AT1.4 on screen, F3.1, F3.2 by voice, F5.2, F5.4, F6.3, BR1, BR2',
    'Run `dart format` on the code base, then make the CI format step blocking',
    'Add widget tests and a mocked `GenieService` to reach 70% coverage of services',
    'Run a 500-user load test and measure app start on a mid-range Android phone (NF1)',
    'Run the 30-reel accuracy test planned for T2',
    'Prototype the Places API behind a Cloud Function to meet the 3 s places target',
    'Refactor `NearbyScreen.build` and `PlaceFinder._fetch` with Extract Function',
    'Audit dependency licences and add third-party notices',
    'Complete a data protection impact assessment and privacy notice for health data',
    'Audit accessibility: VoiceOver and TalkBack labels, contrast and text scaling',
    'Check the market-rate assumption against ONS ASHE 2025 and the token prices against the current price list',
    'Open every reference URL and correct the access dates; update the table of contents in Word',
    'Check that Sections 2.4 and 8 describe what the team actually did (sprints, reviews, dates)',
  ];
  const OWNERS = ['All', 'T. Buradkar', 'T. Buradkar', 'P. Chaudhary', 'All', 'B. Pradhananga', 'Each member', 'P. Chaudhary', 'D. S. Cherukuri', 'D. S. Cherukuri', 'D. S. Cherukuri', 'T. Buradkar', 'T. Buradkar', 'P. Chaudhary', 'B. Pradhananga', 'B. Pradhananga', 'P. Chaudhary', 'B. Pradhananga', 'B. Pradhananga', 'All'];
  B.push({ t: 'table', key: 'todo', caption: 'To do list', cols: [0.5, 6.9, 1.4, 1.2], status: [3],
    head: ['#', 'Action', 'Owner', 'Status'],
    rows: todo.map((t, i) => [String(i + 1), t, OWNERS[i], 'To do']) });

  h2('10.6. Appendix F: Source Code');
  p('The source code is not printed in this report. Repository: [[GitHub or OneDrive URL]], release tag `v1.0.0`. Baseline analysed: https://github.com/flutter/samples/tree/36b4e6e6027d14c89e009212286c393877e90f3f/ai_recipe_generation. Table {T:evidence} lists the evidence files in the `report` folder.');
  B.push({ t: 'table', key: 'evidence', caption: 'Evidence files', cols: [4.6, 5.4],
    head: ['File', 'Contents'],
    rows: [
      ['`evidence/perf_run1_low_first.txt`', 'Timing run with the first Nearby design (low thinking plus retry)'],
      ['`evidence/perf_run2_medium.txt`, `perf_run3_medium.txt`', 'Timing runs with medium thinking for Nearby'],
      ['`evidence/places_model_eval_run.txt`', 'Maps grounding by model and thinking level'],
      ['`evidence/security_rules_test_2026-12-22.txt`', 'Security rules and data-rights test (AT1.1–AT1.5, NF3)'],
      ['`evidence/backend_smoke_test_2026-12-22.txt`', 'End-to-end test of sign-in, rules, mood, recipe, history and Maps'],
      ['`evidence/unit_test_coverage_lcov.info`', 'Line coverage of the unit tests'],
      ['`evidence/metrics_recipe_genie.json`, `metrics_baseline.json`', 'Per-function size, complexity and maintainability'],
      ['`_source/`', 'Scripts and data that draw the figures, compute the estimates and build this document'],
    ] });

  h2('10.7. Appendix G: COCOMO and Function Point Details');
  p(`**COCOMO 81** (Boehm, 1981): effort E = a × KSLOC^b × EAF and duration D = 2.5 × E^d, with d = 0.38, 0.35 and 0.32 for organic, semi-detached and embedded projects; Basic COCOMO uses EAF = 1. **COCOMO II** (Boehm et al., 2000): PM = 2.94 × Size^E × ΠEM with E = 0.91 + 0.01 × ΣSF, and TDEV = 3.67 × PM_NS^F × SCED%/100 with F = 0.28 + 0.2 × (E − 0.91), where PM_NS is the effort without the schedule multiplier and SCED% is 85 for a Low rating. Here E = ${est.cocomo2.E.toFixed(4)}, Size^E = ${est.cocomo2.size_e.toFixed(2)}, nominal PM = ${est.cocomo2.pm_nominal.toFixed(1)}, PM_NS = ${est.cocomo2.pm_ns.toFixed(1)} and F = ${est.cocomo2.F.toFixed(4)}.`);
  const drv = (rows) => rows.map((d) => [d.driver || d.factor, DRIVER_NAMES[d.driver || d.factor] || '', d.rating, d.value.toFixed(2), d.reason || '–']);
  B.push({ t: 'table', key: 'drivers81', caption: `Intermediate COCOMO cost drivers (EAF = ${est.intermediate.eaf.toFixed(3)})`, cols: [0.9, 2.6, 1.1, 1.0, 4.4],
    head: ['Driver', 'Name', 'Rating', 'Value', 'Reason'], rows: drv(est.intermediate.drivers) });
  B.push({ t: 'table', key: 'sf', caption: `COCOMO II scale factors (ΣSF = ${est.cocomo2.sum_sf.toFixed(2)})`, cols: [0.9, 2.6, 1.1, 1.0, 4.4],
    head: ['Factor', 'Name', 'Rating', 'Value', 'Reason'], rows: drv(est.cocomo2.scale_factors) });
  B.push({ t: 'table', key: 'em2', caption: `COCOMO II effort multipliers (EAF = ${est.cocomo2.eaf.toFixed(3)})`, cols: [0.9, 2.6, 1.1, 1.0, 4.4],
    head: ['Driver', 'Name', 'Rating', 'Value', 'Reason'], rows: drv(est.cocomo2.multipliers) });
  const fp = est.fp;
  B.push({ t: 'table', key: 'fp', caption: `IFPUG function point count (UFP = ${fp.ufp}, VAF = ${fp.vaf.toFixed(2)}, AFP = ${fp.afp.toFixed(1)})`, cols: [0.8, 5.6, 0.8, 1.2, 0.8, 0.8],
    head: ['Type', 'Items', 'Count', 'Complexity', 'Weight', 'Points'],
    rows: Object.entries(fp.types).map(([k, v]) => [k, v.items.join('; '), String(v.count), v.complexity, String(v.weight), String(v.points)]) });
  B.push({ t: 'table', key: 'gsc', caption: `General system characteristics (TDI = ${fp.tdi}; VAF = 0.65 + 0.01 × TDI = ${fp.vaf.toFixed(2)})`, cols: [4.2, 0.8, 4.2, 0.8],
    head: ['Characteristic', 'Value', 'Characteristic', 'Value'],
    rows: Array.from({ length: 7 }, (_, i) => [fp.gsc[i].name, String(fp.gsc[i].value), fp.gsc[i + 7].name, String(fp.gsc[i + 7].value)]) });

  h2('10.8. Appendix H: Declaration of Generative AI Use');
  p('In line with the UEL Generative AI policy and the module rules, the group declares the following use of generative AI.');
  B.push({ t: 'table', key: 'ai', caption: 'Declaration of generative AI use', cols: [2.2, 7.8],
    rows: [
      [{ v: '**Tool**' }, 'Anthropic Claude through Claude Code (model Claude Opus 5.5).'],
      [{ v: '**Used for**' }, 'Writing and debugging most of the application code from our SRS v1; designing and running the integration, timing and security tests; drawing the diagrams and charts; computing the COCOMO, function point and cost figures; drafting the text of this report.'],
      [{ v: '**Done by the group**' }, 'SRS v1 (problem statement, requirements, personas, user stories and test plan), the choice of features and of the baseline project, reviewing the app and the test results, and project decisions in group meetings.'],
      [{ v: '**Verification**' }, 'Every number in this report is traceable to a file in the evidence folder; the group reviewed the code and the test results.'],
      [{ v: '**Authorship**' }, 'The group has rewritten the report text in its own words. [[Confirm only when true.]]'],
      [{ v: '**Record**' }, 'The full chat record is kept and can be provided on request (UEL GenAI rule 6).'],
    ] });

  h2('10.9. Appendix I: Meeting Minutes');
  p('Attach the dated and signed minutes of every group meeting, using this template.');
  B.push({ t: 'table', key: 'minutes', caption: 'Meeting minutes template', cols: [2.6, 7.4],
    rows: [
      'Meeting number', 'Date and time', 'Place or link', 'Attendees', 'Apologies', 'Agenda', 'Decisions',
      'Actions (owner, due date)', 'Next meeting', 'Signatures of all members',
    ].map((f) => [{ v: '**' + f + '**' }, '']) });

  return B;
};
