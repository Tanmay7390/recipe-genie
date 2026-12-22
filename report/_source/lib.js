// Layout engine for the CN7021 report: turns a list of plain block objects
// into a docx Document. Content lives in content_*.js; this file only knows
// about layout, numbering, cross-references and the word count.
'use strict';
const fs = require('fs');
const path = require('path');
const {
  Document, Paragraph, TextRun, HeadingLevel, AlignmentType, Table, TableRow, TableCell,
  WidthType, BorderStyle, ShadingType, ImageRun, Header, Footer, PageNumber,
  TableOfContents, LevelFormat, VerticalAlign, TableLayoutType, HeightRule, PageOrientation,
} = require('docx');

const FONT = 'Calibri';
const MONO = 'Consolas';
const PAGE_W = 11906; // A4 in twips
const PAGE_H = 16838;
const MARGIN = 1440; // 1 inch
const CONTENT_W = PAGE_W - 2 * MARGIN; // 9026
const C = {
  ink: '000000', muted: '000000', accent: '000000', head: 'DCE6F1', rule: 'A6A6A6',
  met: 'E2EFDA', partly: 'FFF2CC', notmet: 'F8D7DA', open: 'EDEDED', ph: 'F7F7F7',
};

// ── Inline markup ─────────────────────────────────────────────────────────
// `code`, **bold**, ~italic~, [[placeholder]] (highlighted for the group to fill).
function smart(s) {
  let out = '';
  let dq = false;
  for (let i = 0; i < s.length; i++) {
    const ch = s[i];
    const prev = i ? s[i - 1] : ' ';
    if (ch === '"') { out += dq ? '”' : '“'; dq = !dq; }
    else if (ch === "'") out += /[\s(\[—–/]/.test(prev) ? '‘' : '’';
    else out += ch;
  }
  return out;
}

function runs(text, base = {}) {
  const parts = String(text).split(/(`[^`]+`|\*\*[^*]+\*\*|~[^~]+~|\[\[[^\]]*\]\])/);
  const out = [];
  for (const part of parts) {
    if (!part) continue;
    const r = { font: FONT, ...base };
    if (part.startsWith('`') && part.endsWith('`') && part.length > 1) {
      out.push(new TextRun({ ...r, text: part.slice(1, -1), font: MONO, size: Math.round((base.size || 22) * 0.9) }));
    } else if (part.startsWith('**') && part.endsWith('**') && part.length > 3) {
      out.push(new TextRun({ ...r, text: smart(part.slice(2, -2)), bold: true }));
    } else if (part.startsWith('~') && part.endsWith('~') && part.length > 1) {
      out.push(new TextRun({ ...r, text: smart(part.slice(1, -1)), italics: true }));
    } else if (part.startsWith('[[') && part.endsWith(']]')) {
      out.push(new TextRun({ ...r, text: '[' + part.slice(2, -2) + ']', highlight: 'yellow' }));
    } else {
      out.push(new TextRun({ ...r, text: smart(part) }));
    }
  }
  return out;
}

const plain = (t) => String(t).replace(/`|\*\*|~|\[\[|\]\]/g, '');
const words = (t) => plain(t).split(/\s+/).filter((w) => /[A-Za-z0-9£$%]/.test(w)).length;

// ── PNG size ──────────────────────────────────────────────────────────────
function pngSize(file) {
  const b = fs.readFileSync(file);
  return { w: b.readUInt32BE(16), h: b.readUInt32BE(20), data: b };
}

// ── Building blocks ───────────────────────────────────────────────────────
function para(text, o = {}) {
  return new Paragraph({
    alignment: o.align || AlignmentType.LEFT,
    spacing: { before: o.before ?? 0, after: o.after ?? 120, line: o.line ?? 276 },
    keepNext: !!o.keepNext,
    keepLines: !!o.keepLines,
    indent: o.indent,
    pageBreakBefore: !!o.pageBreakBefore,
    border: o.border,
    children: runs(text, { size: o.size || 22, color: o.color || C.ink, bold: o.bold, italics: o.italic }),
  });
}

const border = (style = BorderStyle.SINGLE, size = 4, color = C.rule) => ({ style, size, color });
const allBorders = (b) => ({ top: b, bottom: b, left: b, right: b });

function widths(weights, total = CONTENT_W) {
  const sum = weights.reduce((a, b) => a + b, 0);
  const w = weights.map((x) => Math.floor((x / sum) * total));
  w[w.length - 1] += total - w.reduce((a, b) => a + b, 0);
  return w;
}

const STATUS = [
  [/^(Met|Pass|Passed|Yes|Done|Verified)\b/, C.met],
  [/^Implemented\b/, 'DEEBF7'],
  [/^(Partly|Partial|Advisory|Planned)\b/, C.partly],
  [/^(Not met|Fail|No)\b/, C.notmet],
  [/^(Open|Not measured|Not run|To do|Pending)\b/, C.open],
];

function cell(v, width, o = {}) {
  const spec = typeof v === 'object' && v !== null && !Array.isArray(v) ? v : { v };
  const lines = Array.isArray(spec.v) ? spec.v : [spec.v ?? ''];
  let fill = spec.fill || o.fill;
  if (!fill && o.status) for (const [re, f] of STATUS) if (re.test(plain(lines[0]))) { fill = f; break; }
  return new TableCell({
    width: { size: width, type: WidthType.DXA },
    columnSpan: spec.span,
    verticalAlign: o.vcenter ? VerticalAlign.CENTER : VerticalAlign.TOP,
    shading: fill ? { fill, type: ShadingType.CLEAR, color: 'auto' } : undefined,
    margins: { top: 50, bottom: 50, left: 90, right: 90 },
    borders: allBorders(border()),
    children: lines.map((t) => new Paragraph({
      alignment: spec.align || o.align || AlignmentType.LEFT,
      spacing: { before: 0, after: 0, line: 252 },
      children: runs(t, { size: o.size || 18, color: C.ink, bold: spec.b || o.bold }),
    })),
  });
}

function table(b) {
  const total = b.width || CONTENT_W;
  const w = widths(b.cols, total);
  const size = b.size || 18;
  const statusCols = new Set(b.status || []);
  const rows = [];
  if (b.head) {
    rows.push(new TableRow({
      tableHeader: true,
      cantSplit: true,
      children: b.head.map((h, i) => cell(h, w[i], { fill: C.head, bold: true, size })),
    }));
  }
  for (const r of b.rows) {
    let col = 0;
    const cells = [];
    r.forEach((v) => {
      const span = (typeof v === 'object' && v && !Array.isArray(v) && v.span) || 1;
      const cw = w.slice(col, col + span).reduce((a, x) => a + x, 0);
      cells.push(cell(v, cw, { size, status: statusCols.has(col), bold: b.firstBold && col === 0 }));
      col += span;
    });
    rows.push(new TableRow({ cantSplit: true, children: cells }));
  }
  return new Table({
    width: { size: total, type: WidthType.DXA },
    columnWidths: w,
    layout: TableLayoutType.FIXED,
    alignment: AlignmentType.CENTER,
    rows,
  });
}

function caption(label, text, o = {}) {
  return new Paragraph({
    alignment: AlignmentType.LEFT,
    keepNext: !!o.keepNext,
    spacing: { before: o.before ?? 60, after: o.after ?? 160, line: 252 },
    children: [
      new TextRun({ text: label + ': ', bold: true, font: FONT, size: 19, color: C.accent }),
      ...runs(text, { size: 19, color: C.muted }),
    ],
  });
}

function figure(b, figDir) {
  const file = path.join(figDir, b.file + '.png');
  const { w, h, data } = pngSize(file);
  let width, height;
  if (b.landscape) {
    // A4 landscape content box: 9.69 in x 6.27 in, less room for the caption.
    const maxW = 930, maxH = 540;
    width = Math.min(maxW, Math.round((maxH * w) / h));
    height = Math.round((width * h) / w);
  } else {
    width = Math.min(Math.round((b.inches || 6.27) * 96), 602);
    height = Math.round((width * h) / w);
  }
  return new Paragraph({
    alignment: AlignmentType.CENTER,
    keepNext: true,
    spacing: { before: 120, after: 40 },
    children: [new ImageRun({
      type: 'png', data, transformation: { width, height },
      altText: { title: b.file, description: plain(b.caption), name: b.file },
    })],
  });
}

// A row of phone screenshots, each with a short label under it.
function shotRow(b, figDir) {
  const n = b.shots.length;
  const total = b.width || CONTENT_W;
  const w = widths(new Array(n).fill(1), total);
  const none = allBorders({ style: BorderStyle.NONE, size: 0, color: 'FFFFFF' });
  const imgW = Math.round((Math.min(...w) / 1440) * 96) - 10;
  return new Table({
    width: { size: total, type: WidthType.DXA },
    columnWidths: w,
    layout: TableLayoutType.FIXED,
    alignment: AlignmentType.CENTER,
    borders: { ...none, insideHorizontal: none.top, insideVertical: none.top },
    rows: [new TableRow({
      cantSplit: true,
      children: b.shots.map(([file, label], i) => {
        const { w: pw, h: ph, data } = pngSize(path.join(figDir, file + '.png'));
        const width = Math.min(imgW, b.px || imgW);
        return new TableCell({
          width: { size: w[i], type: WidthType.DXA },
          borders: none,
          margins: { top: 0, bottom: 0, left: 60, right: 60 },
          children: [
            new Paragraph({ alignment: AlignmentType.CENTER, keepNext: true, spacing: { after: 40 },
              children: [new ImageRun({ type: 'png', data, transformation: { width, height: Math.round((width * ph) / pw) },
                altText: { title: file, description: plain(label), name: file } })] }),
            new Paragraph({ alignment: AlignmentType.CENTER, keepNext: true, spacing: { after: 0, line: 240 },
              children: runs(label, { size: 16, color: C.ink }) }),
          ],
        });
      }),
    })],
  });
}

function placeholderCell(label, width, heightTw) {
  const dash = border(BorderStyle.DASHED, 8, '8C8C8C');
  return new TableCell({
    width: { size: width, type: WidthType.DXA },
    verticalAlign: VerticalAlign.CENTER,
    shading: { fill: C.ph, type: ShadingType.CLEAR, color: 'auto' },
    borders: allBorders(dash),
    margins: { top: 80, bottom: 80, left: 120, right: 120 },
    children: [
      new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 60 },
        children: [new TextRun({ text: 'Image placeholder', bold: true, font: FONT, size: 18, color: C.ink })] }),
      new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 0, line: 252 },
        children: runs(label, { size: 17, color: C.ink, italics: true }) }),
    ],
  });
}

function placeholders(b) {
  const n = b.items.length;
  const total = b.width || CONTENT_W;
  const w = widths(new Array(n).fill(1), total);
  return new Table({
    width: { size: total, type: WidthType.DXA },
    columnWidths: w,
    layout: TableLayoutType.FIXED,
    alignment: AlignmentType.CENTER,
    rows: [new TableRow({
      cantSplit: true,
      height: { value: Math.round((b.height || 2.4) * 1440), rule: HeightRule.ATLEAST },
      children: b.items.map((t, i) => placeholderCell(t, w[i])),
    })],
  });
}

// ── Document assembly ─────────────────────────────────────────────────────
function resolve(blocks) {
  const fig = {}, tab = {};
  let nf = 0, nt = 0;
  for (const b of blocks) {
    if ((b.t === 'fig' || b.t === 'ph' || b.t === 'shots') && b.key) {
      if (fig[b.key]) throw new Error('duplicate figure key ' + b.key);
      fig[b.key] = ++nf;
    }
    if (b.t === 'table' && b.key) {
      if (tab[b.key]) throw new Error('duplicate table key ' + b.key);
      tab[b.key] = ++nt;
    }
  }
  const sub = (s) => String(s).replace(/\{([FT]):([\w-]+)\}/g, (m, kind, key) => {
    const n = (kind === 'F' ? fig : tab)[key];
    if (!n) throw new Error('unknown cross-reference ' + m);
    return String(n); // the text supplies the word: "Table {T:x}", "Figures {F:a} and {F:b}"
  });
  const deep = (v) => (typeof v === 'string' ? sub(v) : Array.isArray(v) ? v.map(deep)
    : v && typeof v === 'object' && !(v instanceof Buffer) ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, deep(x)])) : v);
  return { blocks: blocks.map(deep), fig, tab };
}

function countWords(blocks) {
  let section = 0;
  const per = {};
  for (const b of blocks) {
    if (b.t === 'h1') section = parseInt(b.text, 10) || 0;
    if (section < 1 || section > 8 || b.noCount) continue;
    let n = 0;
    if (b.t === 'p') n = words(b.text);
    if (b.t === 'ul' || b.t === 'ol') n = b.items.reduce((a, t) => a + words(t), 0);
    per[section] = (per[section] || 0) + n;
  }
  const total = Object.values(per).reduce((a, b) => a + b, 0);
  return { total, per };
}

function render(blocks, ctx) {
  const sections = [{ landscape: false, children: [] }];
  let out = sections[0].children;
  const orient = (landscape) => {
    if (sections[sections.length - 1].landscape === landscape) return;
    sections.push({ landscape, children: [] });
    out = sections[sections.length - 1].children;
  };
  let olInstance = 0;
  let figN = 0, tabN = 0;
  for (const b of blocks) {
    orient(!!b.landscape);
    switch (b.t) {
      case 'h1':
        out.push(new Paragraph({ heading: HeadingLevel.HEADING_1, pageBreakBefore: !!b.newPage, children: runs(b.text) }));
        break;
      case 'h2':
        out.push(new Paragraph({ heading: HeadingLevel.HEADING_2, pageBreakBefore: !!b.newPage, children: runs(b.text) }));
        break;
      case 'h3':
        out.push(new Paragraph({ heading: HeadingLevel.HEADING_3, children: runs(b.text) }));
        break;
      case 'p':
        out.push(para(b.text, b));
        break;
      case 'ul':
        for (const t of b.items) {
          out.push(new Paragraph({ numbering: { reference: 'bullets', level: 0 },
            spacing: { after: 60, line: 264 }, children: runs(t, { size: 22, color: C.ink }) }));
        }
        out.push(new Paragraph({ spacing: { after: 40 }, children: [] }));
        break;
      case 'ol':
        olInstance++;
        for (const t of b.items) {
          out.push(new Paragraph({ numbering: { reference: 'numbers', level: 0, instance: olInstance },
            spacing: { after: 60, line: 264 }, children: runs(t, { size: 22, color: C.ink }) }));
        }
        out.push(new Paragraph({ spacing: { after: 40 }, children: [] }));
        break;
      case 'table':
        tabN++;
        if (b.caption) out.push(caption('Table ' + tabN, b.caption, { keepNext: true, before: 120, after: 60 }));
        out.push(table(b));
        out.push(new Paragraph({ spacing: { after: b.note ? 40 : 160 }, children: [] }));
        if (b.note) out.push(para(b.note, { size: 17, color: C.muted, after: 160, line: 252 }));
        break;
      case 'fig':
        figN++;
        out.push(figure(b, ctx.figDir));
        out.push(caption('Figure ' + figN, b.caption));
        break;
      case 'shots':
        figN++;
        out.push(new Paragraph({ keepNext: true, spacing: { before: 120, after: 0 }, children: [] }));
        out.push(shotRow(b, ctx.figDir));
        out.push(caption('Figure ' + figN, b.caption, { before: 80 }));
        break;
      case 'ph':
        figN++;
        out.push(new Paragraph({ keepNext: true, spacing: { before: 120, after: 0 }, children: [] }));
        out.push(placeholders(b));
        out.push(caption('Figure ' + figN, b.caption, { before: 80 }));
        break;
      case 'ref':
        out.push(new Paragraph({ indent: { left: 567, hanging: 567 }, spacing: { after: 100, line: 252 },
          children: runs(b.text, { size: 20, color: C.ink }) }));
        break;
      case 'toc':
        out.push(para('**Table of Contents**', { size: 30, color: C.accent, after: 200 }));
        out.push(new TableOfContents('Table of Contents', { hyperlink: true, headingStyleRange: '1-3' }));
        out.push(para('If the contents list is empty, right-click it in Word and choose ~Update Field~.',
          { size: 17, color: C.muted, before: 120 }));
        break;
      case 'pb':
        out.push(new Paragraph({ pageBreakBefore: true, children: [] }));
        break;
      case 'raw':
        out.push(...b.make(ctx));
        break;
      default:
        throw new Error('unknown block type ' + b.t);
    }
  }
  return sections;
}

function makeDocument(sections, meta) {
  const headerRun = (t) => new Paragraph({ alignment: AlignmentType.RIGHT, spacing: { after: 0 },
    border: { bottom: { style: BorderStyle.SINGLE, size: 4, color: 'D9D9D9', space: 4 } },
    children: runs(t, { size: 16, color: C.ink }) });
  const footer = new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [
    new TextRun({ font: FONT, size: 16, color: C.ink, children: ['Page ', PageNumber.CURRENT, ' of ', PageNumber.TOTAL_PAGES] }),
  ] })] });
  const empty = () => [new Paragraph({ children: [] })];
  const hstyle = (size, color, before, after) => ({
    run: { font: FONT, size, bold: true, color },
    paragraph: { spacing: { before, after, line: 252 }, keepNext: true, keepLines: true },
  });
  return new Document({
    creator: meta.creator,
    title: meta.title,
    description: meta.description,
    features: { updateFields: true },
    styles: {
      default: {
        document: { run: { font: FONT, size: 22, color: C.ink }, paragraph: { spacing: { line: 276 } } },
        heading1: hstyle(30, C.accent, 360, 140),
        heading2: hstyle(25, C.accent, 260, 100),
        heading3: hstyle(22, C.ink, 200, 80),
      },
    },
    numbering: {
      config: [
        { reference: 'bullets', levels: [{ level: 0, format: LevelFormat.BULLET, text: '•', alignment: AlignmentType.LEFT,
          style: { paragraph: { indent: { left: 400, hanging: 260 } } } }] },
        { reference: 'numbers', levels: [{ level: 0, format: LevelFormat.DECIMAL, text: '%1.', alignment: AlignmentType.LEFT,
          style: { paragraph: { indent: { left: 400, hanging: 300 } } } }] },
      ],
    },
    sections: sections.map((sec, i) => ({
      properties: {
        page: {
          size: sec.landscape ? { width: PAGE_W, height: PAGE_H, orientation: PageOrientation.LANDSCAPE } : { width: PAGE_W, height: PAGE_H },
          margin: { top: MARGIN, right: MARGIN, bottom: MARGIN, left: MARGIN, header: 708, footer: 708 },
        },
        titlePage: i === 0,
      },
      headers: i === 0
        ? { default: new Header({ children: [headerRun(meta.header)] }), first: new Header({ children: empty() }) }
        : { default: new Header({ children: [headerRun(meta.header)] }) },
      footers: i === 0 ? { default: footer, first: new Footer({ children: empty() }) } : { default: footer },
      children: sec.children,
    })),
  });
}

module.exports = {
  FONT, CONTENT_W, C, AlignmentType, BorderStyle, runs, para, plain, words, pngSize,
  resolve, countWords, render, makeDocument, Paragraph, TextRun, ImageRun,
};
