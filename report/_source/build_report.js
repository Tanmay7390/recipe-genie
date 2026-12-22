// Builds report/Recipe_Genie_CN7021_Group_Report.docx from the content
// modules, the figures and the measured data.
//
//   cd report/_source && npm install && node build_report.js
'use strict';
const fs = require('fs');
const path = require('path');
const { Packer } = require('docx');
const L = require('./lib');

const ROOT = path.resolve(__dirname, '..');
const OUT = path.join(ROOT, 'Recipe_Genie_CN7021_Group_Report.docx');
const est = JSON.parse(fs.readFileSync(path.join(__dirname, 'data', 'estimates.json'), 'utf8'));
const perf = JSON.parse(fs.readFileSync(path.join(__dirname, 'data', 'perf.json'), 'utf8'));

// ── Measured statistics ───────────────────────────────────────────────────
const APP_RUNS = ['lowfirst_1', 'medium_2', 'medium_3'];
function collect(task, configs, runNames = APP_RUNS) {
  const values = [];
  let grounded = 0;
  for (const r of runNames) {
    for (const x of perf.runs[r]) {
      if (x.task !== task || ![].concat(configs).includes(x.config)) continue;
      values.push(x.seconds);
      const m = /grounded=(\d+)/.exec(x.detail);
      if (m && Number(m[1]) > 0) grounded++;
    }
  }
  if (!values.length) throw new Error(`no data for ${task} ${configs}`);
  const s = [...values].sort((a, b) => a - b);
  const mid = s.length >> 1;
  const median = s.length % 2 ? s[mid] : (s[mid - 1] + s[mid]) / 2;
  return { n: s.length, median, min: s[0], max: s[s.length - 1], grounded };
}

const s1 = (x) => (Math.round(x * 10) / 10).toFixed(1);
const fmt = {
  s1,
  range: (st) => `${s1(st.median)} s (${s1(st.min)}–${s1(st.max)}), n = ${st.n}`,
  money: (x) => '£' + Math.round(x).toLocaleString('en-GB'),
  usd: (x, d) => '$' + x.toFixed(d),
  int: (x) => Math.round(x).toLocaleString('en-GB'),
};

const ctx = {
  figDir: path.join(ROOT, 'figures'),
  est,
  fmt: { ...fmt, est },
  video: collect('video', ['low', 'default']),
  videoLow: collect('video', 'low'),
  videoDef: collect('video', 'default'),
  mood: collect('mood', 'app-defaults'),
  ideaLow: collect('idea', 'low'),
  tap: collect('idea-tap', 'prefetched-after-5s'),
  shopsOld: collect('shops-e2e', 'app-defaults', ['lowfirst_1']),
  shopsNew: collect('shops-e2e', 'app-defaults', ['medium_2', 'medium_3']),
  shopsAll: collect('shops-e2e', 'app-defaults'),
  cache: collect('shops-e2e', 'cache-hit'),
  low: collect('places-pass', ['A-current/low', 'B-search-first/low']),
};
const hyDefault = collect('places-pass', 'A-current/default');
const model = (cfg) => collect('places-model', cfg, ['models_x']);
const medEval = model('gemini-4-hydrogen/medium');
// The 6 timed app searches at medium were all grounded on the first pass
// ("Places usage (quick|first): grounded=6" in evidence/perf_run2/3_medium.txt).
const APP_MEDIUM_FIRST_PASS_GROUNDED = 6;
ctx.medium = { n: medEval.n + ctx.shopsNew.n, grounded: medEval.grounded + APP_MEDIUM_FIRST_PASS_GROUNDED };
ctx.speedup = Math.round((1 - ctx.shopsNew.median / ctx.shopsOld.median) * 100);
const span = (st) => (st.min === st.max ? `${s1(st.min)} s` : `${s1(st.min)}–${s1(st.max)} s`);
ctx.groundingRows = [
  ['`gemini-4-hydrogen`, low', `${ctx.low.grounded} of ${ctx.low.n}`, span(ctx.low)],
  ['`gemini-4-hydrogen`, medium (in use)', `${ctx.medium.grounded} of ${ctx.medium.n}`, `${span(medEval)} (model test)`],
  ['`gemini-4-hydrogen`, default', `${hyDefault.grounded} of ${hyDefault.n}`, span(hyDefault)],
  ...[['gemini-3.5-flash', 'low'], ['gemini-3.5-flash', 'default'], ['gemini-3.5-flash-lite', 'default']].map(([m, t]) => {
    const st = model(`${m}/${t}`);
    return [`\`${m}\`, ${t}`, `${st.grounded} of ${st.n}`, span(st)];
  }),
];

// ── Assemble ──────────────────────────────────────────────────────────────
const blocks = [
  ...require('./content_front')(ctx),
  ...require('./content_main')(ctx),
  ...require('./content_back')(ctx),
];
const { blocks: resolved } = L.resolve(blocks);
const wc = L.countWords(resolved);
ctx.wordCount = wc.total;

// ── Checks ────────────────────────────────────────────────────────────────
const problems = [];
const textOf = (b) => [b.text, b.caption, b.note, ...(b.items || []), ...(b.head || []),
  ...(b.rows || []).flat().map((c) => (c && typeof c === 'object' ? [].concat(c.v).join(' ') : c))].filter(Boolean).join(' ');
const body = resolved.filter((b) => b.t !== 'ref').map(textOf).join(' ');
for (const b of resolved.filter((x) => x.t === 'ref')) {
  const [name, year] = b.cite;
  const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  if (!new RegExp(esc(name) + '[^;]{0,40}?' + esc(year)).test(body)) problems.push(`reference not cited: ${name} (${year})`);
}
for (const b of resolved) {
  const t = textOf(b);
  for (const [mark, re] of [['**', /\*\*/g], ['~', /~/g], ['`', /`/g]]) {
    if (((t.match(re) || []).length) % 2) problems.push(`unbalanced ${mark} in: ${L.plain(t).slice(0, 70)}`);
  }
}
const expect = (cond, what) => { if (!cond) problems.push('prose figure out of date: ' + what); };
expect(ctx.speedup === 62, 'Nearby speed-up 62%');
expect(s1(ctx.shopsNew.median) === '18.8', 'Nearby median 18.8 s');
expect(s1(ctx.videoLow.median) === '7.3' && s1(ctx.videoDef.median) === '7.9', 'video medians');
expect(ctx.video.n === 18, 'video runs 18');
expect(Math.round(ctx.shopsNew.median / 3) === 6, 'six times the 3 s target');
expect((9842 / 3198).toFixed(1) === '3.1', 'size ratio 3.1');
const refCount = resolved.filter((b) => b.t === 'ref').length;
if (refCount > 40) problems.push(`too many references: ${refCount}`);

console.log('Word count (sections 1–8, body text):', wc.total, JSON.stringify(wc.per));
console.log('References:', refCount);
if (problems.length) {
  console.error('Problems:\n  ' + problems.join('\n  '));
  process.exit(1);
}

// ── Render ────────────────────────────────────────────────────────────────
const doc = L.makeDocument(L.render(resolved, ctx), {
  creator: 'CN7021 Group 1.G.B',
  title: 'Recipe Genie – CN7021 Group Report',
  description: 'CN7021 Advanced Software Engineering group report: Recipe Genie',
  header: 'CN7021 Advanced Software Engineering  ·  Recipe Genie  ·  Group 1.G.B',
});
Packer.toBuffer(doc).then((buf) => {
  fs.writeFileSync(OUT, buf);
  console.log('Wrote', path.relative(process.cwd(), OUT), `(${Math.round(buf.length / 1024)} KB)`);
});
