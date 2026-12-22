# CN7021 group report: Recipe Genie

`Recipe_Genie_CN7021_Group_Report.docx` is a **draft** of the CN7021 group report. It follows the module template (sections 1–10) and frames Recipe Genie as an enhancement of the open-source Flutter sample `flutter/samples/ai_recipe_generation` (BSD-3-Clause).

> **Before you submit**
>
> * **Rewrite the text in your own words.** The draft was written with generative AI (see Appendix H). UEL rules say AI-written paragraphs must not be submitted as your own work. AI may only help at sentence level.
> * Keep the AI chat record (UEL GenAI rule 6).
> * Work through Appendix E (To Do List). It covers the yellow placeholders, the git history and screenshots, the signed agreement, the meeting minutes and the tutorials file.

## What is in this folder

| Path | Contents |
|---|---|
| `Recipe_Genie_CN7021_Group_Report.docx` | The report. Open it in Word and accept **Update fields**, or right-click the contents and choose **Update Field**, to fill in the table of contents. |
| `figures/` | All diagrams and charts as PNG (used in the report) and SVG (editable). It also holds `uel_logo.png`. |
| `evidence/` | Raw logs and data behind every number in the report: timing runs, the security-rules test, the smoke test, coverage and code metrics. |
| `_source/` | The generator. `content_*.js` holds the text, `lib.js` the layout and `build_report.js` the statistics and checks. `data/` holds the measured data and estimates, and `tools/` the scripts for figures, estimates and metrics. |

## Word count

The cover shows the count for sections 1–8. It excludes tables, figures, captions, references and appendices. The brief asks for 3,000 words ±10%, so 2,700 to 3,300. Check how your tutor counts. After you rewrite, rebuild the report or count again in Word.

## Rebuilding the document

Needs Node.js 18 or later.

```bash
cd report/_source
npm install
npm run build
```

The build stops with a message in any of these cases:

* a reference is not cited in the text;
* a cross-reference such as `{T:perf}` has no target;
* `**`, `~` or `` ` `` markers are unbalanced;
* a number quoted in the text no longer matches the data.

Text markup in `content_*.js`:

| Markup | Result |
|---|---|
| `**bold**` | bold |
| `~italic~` | italic |
| `` `code` `` | code |
| `[[placeholder]]` | highlighted yellow |
| `Table {T:key}`, `Figure {F:key}` | numbered cross-reference |

## Regenerating figures and estimates

```bash
cd report/_source
python3 -I tools/estimates.py data/estimates.json    # COCOMO 81, COCOMO II, function points, costs
npm run figures                                      # needs Python 3 and Google Chrome
```

## Re-running the measurements

The integration tests run against the live Firebase project on a simulator. Before you run them, register the App Check debug token: see the project README. Never commit the token or paste it into the evidence logs.

```bash
flutter test integration_test/perf_eval_test.dart -d <simulator-id>        # NF1 timings (PERF| lines)
flutter test integration_test/security_rules_test.dart -d <simulator-id>   # NF3, AT1.1–AT1.5
flutter test integration_test/backend_smoke_test.dart -d <simulator-id>    # end-to-end smoke test
flutter test --coverage test                                               # unit tests and coverage
python3 -I report/_source/tools/perf_summary.py out.json run1=perf.log     # summarise PERF lines
```
