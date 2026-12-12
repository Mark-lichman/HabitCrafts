// Generates opm-sheet-extraction.drawio (4 OPDs): a learner adds a study sheet in the app, a
// server function reads it, and its items join the course (plan 2026-12-11 onboarding, draft).
// It builds on opm-lesson-extraction (SD Content Extracting, SD3 Structured Sources) and on
// opm-goals (SD1 Starter Tree Building). Object names match those files where the thing is the same.
// Edit coords here, re-run:
//   node docs/opm-sheet-extraction.gen.js [out.drawio]
// Every link but a 'part' link has a process at one end: never join two objects with a procedural link.
const fs = require('fs');
const OUT = process.argv[2] || __dirname + '/opm-sheet-extraction.drawio';

const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const dot = ' &#183; ';
const lbl = (title, detail) =>
  esc(`<b>${title}</b>`) + (detail ? esc('<br><font style="font-size:10px;color:#4d4d4d">') + esc(detail).replace(/\|/g, esc('<br>')) + esc('</font>') : '');

const S = {
  obj:    'rounded=0;whiteSpace=wrap;html=1;fillColor=#d5e8d4;strokeColor=#82b366;strokeWidth=2;fontSize=12;verticalAlign=middle;spacing=4;',
  objTop: 'rounded=0;whiteSpace=wrap;html=1;fillColor=#d5e8d4;strokeColor=#82b366;strokeWidth=2;fontSize=12;verticalAlign=top;spacingTop=6;',
  store:  'shape=cylinder3;boundedY=0.25;whiteSpace=wrap;html=1;fillColor=#e1d5e7;strokeColor=#9673a6;strokeWidth=2;fontSize=12;',
  // A process fill names who runs it: blue is an AI model call, grey is our own code, orange is the learner.
  lm:     'ellipse;whiteSpace=wrap;html=1;fillColor=#dae8fc;strokeColor=#6c8ebf;strokeWidth=2;fontSize=12;',
  lmZ:    'ellipse;whiteSpace=wrap;html=1;fillColor=#b8d4f5;strokeColor=#1f5fa9;strokeWidth=3;fontSize=12;',
  det:    'ellipse;whiteSpace=wrap;html=1;fillColor=#f0f0f0;strokeColor=#808080;strokeWidth=2;fontSize=12;',
  detZ:   'ellipse;whiteSpace=wrap;html=1;fillColor=#f0f0f0;strokeColor=#1f5fa9;strokeWidth=3;fontSize=12;',
  human:  'ellipse;whiteSpace=wrap;html=1;fillColor=#ffe6cc;strokeColor=#d79b00;strokeWidth=2;fontSize=12;',
  ctrl:   'rounded=0;whiteSpace=wrap;html=1;fillColor=#fff2cc;strokeColor=#d6b656;strokeWidth=2;fontSize=12;',
  state:  'rounded=1;arcSize=50;whiteSpace=wrap;html=1;fillColor=#ffffff;strokeColor=#82b366;fontSize=11;',
  frame:  'rounded=1;arcSize=4;whiteSpace=wrap;html=1;fillColor=none;strokeColor=#6c8ebf;strokeWidth=2;dashed=1;dashPattern=12 6;verticalAlign=top;fontSize=15;fontStyle=1;spacingTop=6;',
  server: 'rounded=1;arcSize=3;whiteSpace=wrap;html=1;fillColor=#f7f9fc;strokeColor=#9aa9bd;strokeWidth=1;dashed=1;verticalAlign=top;align=left;fontSize=11;spacingLeft=8;spacingTop=4;fontColor=#556070;',
  note:   'text;html=1;whiteSpace=wrap;align=left;verticalAlign=top;fillColor=#f5f5f5;strokeColor=#b3b3b3;fontSize=11;spacing=10;',
  gap:    'rounded=0;whiteSpace=wrap;html=1;fillColor=#fff5f5;strokeColor=#d64545;strokeWidth=1.5;dashed=1;fontSize=11;fontColor=#8a1f1f;align=left;spacing=8;verticalAlign=top;',
};

const E = {
  consume: 'endArrow=block;endFill=1;strokeColor=#333333;',
  result:  'endArrow=block;endFill=1;strokeColor=#333333;',
  instr:   'endArrow=oval;endFill=0;strokeColor=#333333;',
  agent:   'endArrow=oval;endFill=1;strokeColor=#333333;',
  effect:  'startArrow=block;startFill=1;endArrow=block;endFill=1;strokeColor=#333333;',
  part:    'endArrow=none;startArrow=block;startFill=1;startSize=14;strokeColor=#333333;',
  exhibit: 'endArrow=none;startArrow=block;startFill=0;startSize=14;strokeColor=#333333;',
  invoke:  'endArrow=openThin;endFill=0;strokeColor=#e07b00;strokeWidth=2.5;dashed=1;dashPattern=10 5;',
};

let cells = [];
const node = (id, style, x, y, w, h, title, detail) =>
  cells.push(`<mxCell id="${id}" value="${lbl(title, detail)}" style="${style}" vertex="1" parent="1"><mxGeometry x="${x}" y="${y}" width="${w}" height="${h}" as="geometry"/></mxCell>`);
const raw = (id, style, x, y, w, h, value) =>
  cells.push(`<mxCell id="${id}" value="${value}" style="${style}" vertex="1" parent="1"><mxGeometry x="${x}" y="${y}" width="${w}" height="${h}" as="geometry"/></mxCell>`);

let ei = 0;
const edge = (kind, src, tgt, opts = {}) => {
  const { exit, entry, label = '', pts = [] } = opts;
  let st = 'edgeStyle=orthogonalEdgeStyle;rounded=0;html=1;jettySize=12;strokeWidth=1.6;' + E[kind];
  if (exit) st += `exitX=${exit[0]};exitY=${exit[1]};exitDx=0;exitDy=0;`;
  if (entry) st += `entryX=${entry[0]};entryY=${entry[1]};entryDx=0;entryDy=0;`;
  const arr = pts.length ? `<Array as="points">${pts.map(p => `<mxPoint x="${p[0]}" y="${p[1]}"/>`).join('')}</Array>` : '';
  cells.push(`<mxCell id="e${ei++}" value="${esc(label).replace(/\|/g, esc('<br>'))}" style="${st}fontSize=10;fontColor=#555555;labelBackgroundColor=#ffffff;" edge="1" parent="1" source="${src}" target="${tgt}"><mxGeometry relative="1" as="geometry">${arr}</mxGeometry></mxCell>`);
};

const page = (name, id, w, h) => {
  const body = cells.join('\n        ');
  cells = [];
  return `  <diagram name="${name}" id="${id}">
    <mxGraphModel dx="1600" dy="1000" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="${w}" pageHeight="${h}" math="0" shadow="0">
      <root><mxCell id="0"/><mxCell id="1" parent="0"/>
        ${body}
      </root>
    </mxGraphModel>
  </diagram>`;
};

const LEGEND = (extra) => esc('<b>Legend</b><br>'
  + 'green rectangle = object &#183; yellow = agent or control object &#183; purple cylinder = Firestore or Storage<br>'
  + '<b style="color:#1f5fa9">blue ellipse = an AI model call</b> (server only) &#183; <b style="color:#666">grey ellipse = our own code</b> &#183; '
  + '<b style="color:#b07000">orange ellipse = the learner</b> &#183; thick blue outline = in-zoomed on its own page<br>'
  + 'dashed grey box = runs on the server (a Cloud Function) &#183; <b style="color:#8a1f1f">red dashed box = an open question</b><br>'
  + '&#8594; solid = consumption / result &#183; &#8596; = effect &#183; &#8212;&#9675; = instrument &#183; &#8212;&#9679; = agent &#183; &#9650; = aggregation &#183; &#9651; = exhibition<br>'
  + '<b style="color:#e07b00">&#8212; &#8212;&#8594; orange dashed = an asynchronous hop</b>: the next process starts from the object alone, and can retry from it'
  + (extra ? '<br>' + extra : ''));

/* ═══════════════════════ SD — Sheet Adding ═══════════════════════ */

raw('F0', S.frame, 330, 40, 1260, 1160, esc('<b>Sheet Adding</b> &#8212; in-zoomed. A learner adds a study sheet, on the phone or the web. Onboarding step 3, and + Add a sheet in Library.'));
raw('SRV0', S.server, 360, 410, 700, 300, esc('<b>Server</b>: the extractMaterial Cloud Function'));

node('LRN', S.ctrl, 60, 90, 230, 50, 'Learner', 'a new account, or Mark');
node('SHEET', S.obj, 60, 200, 230, 90, 'Study Sheet', 'a photo, a PDF or a document|shape: text, table, picture table,|image or sheet (lesson extraction SD3)');
node('SMP', S.store, 60, 330, 230, 90, 'Sample Sheets', 'samples/jp/{sampleId}|read-only, any signed-in learner|Mari&#39;s sheets, with her permission');
node('KANA', S.store, 60, 470, 230, 90, 'Starter Course', 'built-in items: hiragana, katakana|for &#34;I am new to Japanese&#34;|samples/jp/starter');

node('CAP', S.human, 380, 80, 300, 70, 'Sheet Capturing', 'Take a photo or Choose a file');
node('SPK', S.human, 720, 80, 300, 70, 'Sample Picking', 'No sheet yet? Try a sample');
node('UPL', S.det, 380, 200, 300, 70, 'Sheet Uploading', 'the app writes the file, then the job|size and page limits checked first');
node('SFL', S.store, 720, 190, 300, 90, 'Sheet File', 'Storage: users/{uid}/sheets/{sheetId}/|the original, kept for the review crop');
node('JOB', S.objTop, 1080, 180, 470, 200, 'Sheet Job', 'users/{uid}/jp_sheet_jobs/{sheetId}|stage ' + dot + 'progress ' + dot + 'reason ' + dot + 'attempts ' + dot + 'cost');
node('J1', S.state, 1095, 270, 105, 30, 'queued', '');
node('J2', S.state, 1210, 270, 105, 30, 'reading', '');
node('J3', S.state, 1325, 270, 110, 30, 'needs review', '');
node('J4', S.state, 1445, 270, 95, 30, 'added', '');
node('J5', S.state, 1095, 315, 105, 30, 'failed', '');
node('J6', S.state, 1210, 315, 125, 30, 'over the limit', '');
node('J7', S.state, 1345, 315, 120, 30, 'not Japanese', '');

node('CGD', S.det, 390, 450, 300, 80, 'Cost Guarding', 'App Check token ' + dot + 'pages a day|uploads a day ' + dot + 'a monthly spend cap');
node('LED', S.store, 730, 440, 300, 90, 'Usage Ledger', 'users/{uid}/jp_usage/{yyyy-mm}|pages, calls and cost per account');
node('SEX', S.lmZ, 390, 590, 300, 90, 'Sheet Extracting', 'read the pages, type the items|in-zoomed in OPD SD1');
node('FND', S.objTop, 730, 580, 300, 110, 'Found Items', 'each item: kind ' + dot + 'fields ' + dot + 'confidence|source: page and box on the sheet|state: needs review');

node('REV', S.human, 380, 760, 300, 80, 'Item Reviewing', '&#34;Here is what we found&#34;|fix a line, remove a line, Looks right');
node('ADD', S.det, 720, 760, 300, 80, 'Item Adding', 'one batch on Looks right|the job changes to added');
node('LIT', S.store, 1080, 750, 470, 100, 'Learner Items', 'users/{uid}/jp_items/{itemId}|private to the account ' + dot + 'provenance: extracted, sample or starter|synced to the phone and the web live (opm-goals SD2)');

node('CMG', S.det, 380, 900, 300, 80, 'Catalog Merging', 'Course + Learner Items + Starter Course|one id space, duplicates joined');
node('CRS', S.obj, 720, 900, 300, 70, 'Course', 'uploaded by the course pipeline|(optional: a new account has none)');
node('CAT', S.obj, 1080, 900, 470, 70, 'Lesson Catalog', 'every item the account can study|grouped by sheet, for the starter tree and Library');
node('STB', S.detZ, 380, 1040, 300, 80, 'Starter Tree Building', 'the sheet&#39;s items become the first skill|opm-goals SD1');
node('PLN', S.det, 720, 1040, 300, 80, 'Planning', 'the first lesson draws from any items|lesson extraction SD5 (#322)');

edge('agent', 'LRN', 'CAP', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'SHEET', 'CAP', { exit: [1, 0.3], entry: [0.1, 0.8], pts: [[340, 227], [340, 136]] });
edge('agent', 'LRN', 'SPK', { exit: [0.5, 0], entry: [0.5, 0], pts: [[175, 60], [870, 60]] });
edge('invoke', 'CAP', 'UPL', { exit: [0.5, 1], entry: [0.5, 0] });
edge('result', 'UPL', 'SFL', { exit: [1, 0.5], entry: [0, 0.5] });
edge('result', 'UPL', 'JOB', { exit: [0.5, 1], entry: [0, 0.8], pts: [[530, 300], [1060, 300], [1060, 340]], label: 'queued' });
edge('invoke', 'JOB', 'CGD', { exit: [0.2, 1], entry: [0.5, 0], pts: [[1174, 420], [540, 420]], label: 'job created' });
edge('effect', 'CGD', 'LED', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'CGD', 'SEX', { exit: [0.5, 1], entry: [0.5, 0], label: 'under the limit' });
edge('instr', 'SFL', 'SEX', { exit: [0.15, 1], entry: [1, 0.3], pts: [[765, 560], [720, 560], [720, 617]] });
edge('result', 'SEX', 'FND', { exit: [1, 0.6], entry: [0, 0.6] });
edge('effect', 'SEX', 'JOB', { exit: [1, 0.2], entry: [0.5, 1], pts: [[1315, 608]], label: 'stage, progress' });
edge('consume', 'FND', 'REV', { exit: [0.2, 1], entry: [0.5, 0], pts: [[790, 730], [530, 730]] });
edge('agent', 'LRN', 'REV', { exit: [0, 0.5], entry: [0, 0.5], pts: [[40, 115], [40, 800]] });
edge('invoke', 'REV', 'ADD', { exit: [1, 0.5], entry: [0, 0.5], label: 'Looks right' });
edge('result', 'ADD', 'LIT', { exit: [1, 0.5], entry: [0, 0.5] });
edge('consume', 'SPK', 'SMP', { exit: [0.5, 1], entry: [1, 0.3], pts: [[870, 170], [320, 170], [320, 357]] });
edge('result', 'SPK', 'LIT', { exit: [1, 0.5], entry: [0.9, 0], pts: [[1503, 115]], label: 'a copy, provenance sample' });
edge('instr', 'LIT', 'CMG', { exit: [0.1, 1], entry: [1, 0.3], pts: [[1127, 880], [700, 880], [700, 924]] });
edge('instr', 'KANA', 'CMG', { exit: [0.5, 1], entry: [0, 0.5], pts: [[175, 940]] });
edge('instr', 'CRS', 'CMG', { exit: [0, 0.5], entry: [1, 0.6] });
edge('result', 'CMG', 'CAT', { exit: [0.5, 1], entry: [0.5, 1], pts: [[530, 1000], [1315, 1000]] });
edge('instr', 'CAT', 'STB', { exit: [0.3, 0], entry: [1, 0.3], pts: [[1221, 880], [1060, 880], [1060, 1064]] });
edge('instr', 'CAT', 'PLN', { exit: [0.7, 0], entry: [1, 0.5], pts: [[1409, 880], [1570, 880], [1570, 1080]] });

raw('LEG0', S.note, 40, 1230, 600, 190, LEGEND('<b>SD rule:</b> no item reaches the catalog before the learner taps Looks right. A failed or over-the-limit job keeps the Sheet File and offers Try again. The learner can leave the screen while the job runs.'));
raw('Q0', S.gap, 680, 1230, 600, 150, esc('<b>Open</b><br>Q1: Does a sample copy into Learner Items (shown), or does the catalog read Sample Sheets in place?<br>Q2: The limits: pages a day, uploads a day, the monthly cap.<br>Q3: Does Item Adding also write the sheet as a Library entry, or does Library read Learner Items grouped by sheetId?'));

const p0 = page('SD &#8212; Sheet Adding', 'opd-sd', 1620, 1450);

/* ═══════════════════════ SD1 — Sheet Extracting ═══════════════════════ */
// The in-zoom of Sheet Extracting: the extractMaterial Cloud Function. Each stage reads one object
// and writes one object (the asynchrony rule of opm-lesson-extraction), so a stage can retry alone.

raw('F1', S.frame, 330, 40, 1280, 1380, esc('<b>SD1 &#8212; Sheet Extracting</b> &#8212; in-zoomed. All on the server. Each stage writes its output to the job, so a retry starts from the last good stage.'));

node('SFL1', S.store, 60, 80, 230, 90, 'Sheet File', 'the original upload');
node('LLM', S.ctrl, 60, 240, 230, 70, 'LLM Engine', 'Claude, with vision|ANTHROPIC_API_KEY in Secret Manager');
node('OCR', S.ctrl, 60, 360, 230, 80, 'OCR Engine', 'Cloud Vision, Japanese|a cross-check, never the only reader');
node('SPEC', S.ctrl, 60, 490, 230, 80, 'Extraction Spec', 'one prompt per shape|the A3 prompt from the extraction lab');
node('TAX', S.ctrl, 60, 620, 230, 70, 'Item Taxonomy', 'kinds and fields, in-zoomed in SD2');
node('CRS1', S.obj, 60, 740, 230, 70, 'Course + Learner Items', 'for duplicates');
node('CONJ', S.ctrl, 60, 860, 230, 70, 'Conjugation Engine', 'plain code (lesson extraction SD3)');

node('PRN', S.det, 380, 80, 300, 80, 'Page Rendering', 'a page image per page, at most 4 pages|the PDF text layer, when there is one');
node('PGS', S.obj, 720, 80, 360, 80, 'Rendered Pages', 'page image ' + dot + 'text layer (or none)|page count ' + dot + 'size');

node('SCL', S.lm, 380, 210, 300, 80, 'Sheet Classifying', 'one call on page 1');
node('PRF', S.objTop, 720, 200, 360, 120, 'Sheet Profile', 'subject ' + dot + 'shape ' + dot + 'script (kana, kanji, romaji)|level guess ' + dot + 'topic ' + dot + 'confidence');
node('PF1', S.state, 735, 280, 100, 28, 'Japanese', '');
node('PF2', S.state, 845, 280, 110, 28, 'not Japanese', '');
node('PF3', S.state, 965, 280, 100, 28, 'unclear', '');

node('TRN', S.lm, 380, 380, 300, 90, 'Transcribing', 'the model reads each page image;|OCR reads it too; cells that differ|are flagged for review');
node('CPG', S.obj, 720, 380, 360, 90, 'Canonical Page', 'text blocks in reading order ' + dot + 'tables as cells|furigana kept beside its word|each block: page and box ' + dot + 'agreement');

node('ROM', S.det, 380, 520, 300, 70, 'Romaji Converting', 'only when the script is romaji (L1-roma.pdf)|romaji to kana by table, then checked');

node('MIN', S.lm, 380, 640, 300, 90, 'Item Mining', 'the shape picks the prompt:|text, table, picture table, image');
node('RIT', S.obj, 720, 640, 360, 90, 'Raw Items', 'one per word, pair, point, row|each cites its block on the page');

node('TYP', S.lm, 380, 790, 300, 80, 'Item Typing', 'kind and fields from the taxonomy|level ' + dot + 'uses ' + dot + 'meaning in English');
node('TIT', S.obj, 720, 790, 360, 80, 'Typed Items', 'kind ' + dot + 'surface ' + dot + 'reading ' + dot + 'meaning|examples ' + dot + 'level ' + dot + 'uses ' + dot + 'source');

node('VAL', S.det, 380, 930, 300, 90, 'Validating', 'no model: kana and ruby check ' + dot + 'fields|duplicates in the course ' + dot + 'a verb pair|or form the engine cannot make');
node('VRS', S.obj, 720, 930, 360, 90, 'Validation Result', 'per item: pass, fix, or drop|with the reason ' + dot + 'duplicate of (id)');

node('ASM', S.det, 380, 1080, 300, 80, 'Assembling', 'Typed Items + Validation Result|low confidence items marked');
node('FND1', S.objTop, 720, 1070, 360, 100, 'Found Items', 'state: needs review|confidence per item ' + dot + 'page crop per item');
node('JOB1', S.objTop, 1180, 1070, 400, 120, 'Sheet Job', 'every stage writes its stage and progress');
node('JB1', S.state, 1195, 1140, 110, 28, 'needs review', '');
node('JB2', S.state, 1315, 1140, 80, 28, 'failed', '');
node('JB3', S.state, 1405, 1140, 140, 28, 'not Japanese', '');

edge('consume', 'SFL1', 'PRN', { exit: [1, 0.5], entry: [0, 0.5] });
edge('result', 'PRN', 'PGS', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'PRN', 'SCL', { exit: [0.5, 1], entry: [0.5, 0] });
edge('instr', 'PGS', 'SCL', { exit: [0.2, 1], entry: [1, 0.3], pts: [[792, 190], [700, 190], [700, 234]] });
edge('instr', 'LLM', 'SCL', { exit: [1, 0.3], entry: [0, 0.5], pts: [[340, 261], [340, 250]] });
edge('result', 'SCL', 'PRF', { exit: [1, 0.6], entry: [0, 0.4] });
edge('invoke', 'SCL', 'TRN', { exit: [0.5, 1], entry: [0.5, 0], label: 'Japanese' });
edge('instr', 'PRF', 'TRN', { exit: [0.1, 1], entry: [1, 0.3] });
edge('instr', 'LLM', 'TRN', { exit: [1, 0.8], entry: [0, 0.3], pts: [[330, 296], [330, 407]] });
edge('instr', 'OCR', 'TRN', { exit: [1, 0.5], entry: [0, 0.7] });
edge('result', 'TRN', 'CPG', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'TRN', 'ROM', { exit: [0.5, 1], entry: [0.5, 0], label: 'romaji' });
edge('effect', 'ROM', 'CPG', { exit: [1, 0.5], entry: [0.3, 1], pts: [[828, 555]] });
edge('invoke', 'ROM', 'MIN', { exit: [0.5, 1], entry: [0.5, 0] });
edge('instr', 'CPG', 'MIN', { exit: [0.6, 1], entry: [1, 0.3], pts: [[936, 610], [700, 610], [700, 667]] });
edge('instr', 'SPEC', 'MIN', { exit: [1, 0.5], entry: [0, 0.4] });
edge('instr', 'LLM', 'MIN', { exit: [0.9, 1], entry: [0, 0.7], pts: [[267, 470], [320, 470], [320, 703]] });
edge('result', 'MIN', 'RIT', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'MIN', 'TYP', { exit: [0.5, 1], entry: [0.5, 0] });
edge('consume', 'RIT', 'TYP', { exit: [0.2, 1], entry: [1, 0.3], pts: [[792, 760], [700, 760], [700, 814]] });
edge('instr', 'TAX', 'TYP', { exit: [1, 0.5], entry: [0, 0.5], pts: [[340, 655], [340, 830]] });
edge('result', 'TYP', 'TIT', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'TYP', 'VAL', { exit: [0.5, 1], entry: [0.5, 0] });
edge('instr', 'TIT', 'VAL', { exit: [0.2, 1], entry: [1, 0.3], pts: [[792, 900], [700, 900], [700, 957]] });
edge('instr', 'CRS1', 'VAL', { exit: [1, 0.5], entry: [0, 0.4], pts: [[330, 775], [330, 966]] });
edge('instr', 'CONJ', 'VAL', { exit: [1, 0.5], entry: [0, 0.8] });
edge('result', 'VAL', 'VRS', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'VAL', 'ASM', { exit: [0.5, 1], entry: [0.5, 0] });
edge('consume', 'VRS', 'ASM', { exit: [0.2, 1], entry: [1, 0.3], pts: [[792, 1050], [700, 1050], [700, 1104]] });
edge('result', 'ASM', 'FND1', { exit: [1, 0.5], entry: [0, 0.5] });
edge('effect', 'ASM', 'JB1', { exit: [0.5, 1], entry: [0.5, 1], pts: [[530, 1210], [1250, 1210]], label: 'needs review' });
edge('effect', 'SCL', 'JB3', { exit: [0, 0.8], entry: [1, 0.5], pts: [[350, 274], [350, 1230], [1600, 1230], [1600, 1154]], label: 'not Japanese: stop, say so' });

raw('LEG1', S.note, 40, 1450, 620, 200, LEGEND('<b>SD1 rule:</b> OCR narrows the review, it never replaces it. Every item cites the page and box it came from, so the review screen shows the crop beside the line. A sheet past 4 pages is cut to 4, and the learner is told.'));
raw('Q1', S.gap, 700, 1450, 620, 200, esc('<b>Open</b><br>Q4: OCR Engine: Cloud Vision as a cross-check (shown), Claude vision alone, or Windows OCR offline only?<br>Q5: The model per stage: one strong model for Transcribing and Item Mining, a cheaper one for Classifying and Typing?<br>Q6: Does Romaji Converting keep the romaji as an accepted answer?<br>Q7: The A3 prompt scored 0.99 on Minna slides only. A table prompt for sheets like Mari&#39;s needs its own eval first.'));

const p1 = page('SD1 &#8212; Sheet Extracting', 'opd-sd1', 1640, 1690);

/* ═══════════════════════ SD2 — Item Taxonomy ═══════════════════════ */
// The kinds an item can be. A general layer (any subject) and the Japanese kinds under it, so a
// later subject adds its own kinds under the same general ones. Today only Japanese runs.

raw('F2', S.frame, 330, 40, 1280, 1120, esc('<b>SD2 &#8212; Item Taxonomy</b> &#8212; general kinds on top, Japanese kinds under them. Today only Japanese runs.'));

node('SUBJ', S.objTop, 380, 90, 260, 70, 'Subject', 'Japanese (today) ' + dot + 'a later subject');
node('MAT', S.objTop, 680, 90, 260, 70, 'Material', 'a study sheet, a sample, the starter course');
node('ITM', S.objTop, 980, 80, 560, 190, 'Item', 'kind ' + dot + 'surface ' + dot + 'reading ' + dot + 'meaning (English) ' + dot + 'examples|level (framework: value, JLPT N5) ' + dot + 'uses ' + dot + 'topic|source: material, page, box ' + dot + 'confidence|provenance: course, extracted, sample, starter|formats: pick, hear, say, write (from the kind)');
node('SKL', S.objTop, 380, 200, 260, 70, 'Skill', 'a small goal: items grouped|by the sheet&#39;s topic');
node('GOL', S.objTop, 680, 200, 260, 70, 'Goal', 'a big goal, which can hold up|the north star (#394)');

node('G1', S.obj, 380, 360, 220, 70, 'Term', 'one thing with a meaning');
node('G2', S.obj, 620, 360, 220, 70, 'Pattern', 'a rule with slots');
node('G3', S.obj, 860, 360, 220, 70, 'Table', 'rows that belong together');
node('G4', S.obj, 1100, 360, 220, 70, 'Paradigm', 'one base, many forms');
node('G5', S.obj, 1340, 360, 220, 70, 'Symbol', 'a written sign and its sound');

node('J1', S.obj, 380, 520, 220, 80, 'Vocabulary', 'word ' + dot + 'kana ' + dot + 'kanji twin|catalog type vocabulary');
node('J2', S.obj, 380, 620, 220, 70, 'Counter', 'counts things, people, times');
node('J3', S.obj, 620, 520, 220, 80, 'Grammar Point', 'pattern ' + dot + 'requires forms|catalog type grammar_point');
node('J4', S.obj, 620, 620, 220, 70, 'Particle', 'catalog type particle');
node('J5', S.obj, 860, 520, 220, 80, 'Verb Pair', 'transitive and intransitive|catalog type verb_pair');
node('J6', S.obj, 860, 620, 220, 70, 'Reference Table', 'numbers, dates, counters');
node('J7', S.obj, 1100, 520, 220, 80, 'Conjugation', 'a verb&#39;s forms|catalog type conjugation');
node('J8', S.obj, 1340, 520, 220, 80, 'Kana', 'hiragana, katakana|new: the starter course');
node('J9', S.obj, 1340, 620, 220, 70, 'Kanji', 'from kanji_n5_n4.json|waits until the course has kanji');

edge('part', 'SUBJ', 'MAT', { exit: [1, 0.5], entry: [0, 0.5] });
edge('part', 'MAT', 'ITM', { exit: [1, 0.5], entry: [0, 0.4] });
edge('part', 'SKL', 'ITM', { exit: [0.5, 1], entry: [0.3, 1], pts: [[510, 300], [1148, 300]], label: 'groups' });
edge('part', 'GOL', 'SKL', { exit: [0, 0.5], entry: [1, 0.5] });
[['G1', 'J1'], ['G1', 'J2'], ['G2', 'J3'], ['G2', 'J4'], ['G3', 'J5'], ['G3', 'J6'], ['G4', 'J7'], ['G5', 'J8'], ['G5', 'J9']]
  .forEach(([g, j]) => edge('exhibit', g, j, { exit: [0.5, 1], entry: [0.5, 0] }));
node('KND', S.ctrl, 980, 290, 560, 40, 'kind', 'a general kind (row 1) or a Japanese kind (row 2)');

node('FMT', S.det, 380, 760, 300, 80, 'Format Picking', 'plain code: the kind picks the formats|and the card templates');
node('FMO', S.obj, 720, 760, 380, 80, 'Formats', 'Vocabulary: pick, hear, say, write|Verb Pair: transitive, intransitive cards|Kana: pick, hear, write ' + dot + 'Grammar Point: fill, cloze');
node('GRP', S.det, 380, 880, 300, 80, 'Skill Proposing', 'one skill per sheet topic|the first skill of the starter tree');
node('SKO', S.obj, 720, 880, 380, 80, 'Proposed Skills', 'opm-goals SD1|the sheet&#39;s skill opens now');
edge('instr', 'ITM', 'FMT', { exit: [0.1, 1], entry: [1, 0.3], pts: [[1036, 730], [700, 730], [700, 784]] });
edge('result', 'FMT', 'FMO', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'ITM', 'GRP', { exit: [0.05, 1], entry: [1, 0.7], pts: [[1008, 740], [710, 740], [710, 936]] });
edge('result', 'GRP', 'SKO', { exit: [1, 0.5], entry: [0, 0.5] });

raw('LEG2', S.note, 40, 1180, 620, 170, LEGEND('<b>SD2 rule:</b> a Japanese kind always sits under one general kind. The app reads the general kind for layout and goals, and the Japanese kind for cards. A new subject adds kinds under the same general ones.'));
raw('Q2', S.gap, 700, 1180, 620, 170, esc('<b>Open</b><br>Q8: Is Symbol a general kind, or is Kana a Term with a sound?<br>Q9: Learner items and course items share one id space. Does a learner item that matches a course item merge into it, or stay beside it?<br>Q10: Level: JLPT only for Japanese (the lesson extraction open question).'));

const p2 = page('SD2 &#8212; Item Taxonomy', 'opd-sd2', 1640, 1380);

/* ═══════════════════════ SD3 — Extraction Evaluating ═══════════════════════ */
// The gate before sheet upload ships, and the loop after. It reuses lesson extraction SD2
// (one metric set per module) for the new stages.

raw('F3', S.frame, 330, 40, 1260, 820, esc('<b>SD3 &#8212; Extraction Evaluating</b> &#8212; offline, before release and after. Lesson extraction SD2 is the model.'));

node('EVS', S.store, 60, 90, 230, 110, 'Eval Set', 'real sheets, with gold items:|Mari&#39;s verb pairs ' + dot + 'Minna L20 p4|a romaji lesson ' + dot + 'counters ' + dot + 'a photo');
node('OPR', S.ctrl, 60, 260, 230, 60, 'Mark', 'writes the gold items');
node('RUN', S.det, 380, 90, 300, 80, 'Eval Running', 'runs SD1 on every sheet|in the extraction lab');
node('RPT', S.objTop, 720, 80, 400, 130, 'Eval Report', 'per stage: DET and JUDGE metrics|item recall ' + dot + 'item precision ' + dot + 'kana validity|duplicate rate ' + dot + 'cost per page ' + dot + 'seconds per page');
node('GATE', S.human, 380, 260, 300, 80, 'Release Gating', 'Mark compares the report|to the bar before upload ships');
node('BAR', S.ctrl, 720, 260, 400, 70, 'Release Bar', 'recall 0.95 ' + dot + 'precision 0.95 ' + dot + 'kana validity 1.0|cost per page under the cap');
node('EDT', S.obj, 380, 420, 300, 80, 'Learner Edits', 'each fix or remove on the review screen|kept with the job');
node('OPT', S.lm, 720, 410, 400, 90, 'Optimizing', 'edits become new gold rows and prompt|changes, on its own clock (DSPy)');
node('SPC3', S.ctrl, 720, 560, 400, 60, 'Extraction Spec', 'a new prompt version per shape');

edge('agent', 'OPR', 'EVS', { exit: [0.5, 0], entry: [0.5, 1] });
edge('instr', 'EVS', 'RUN', { exit: [1, 0.5], entry: [0, 0.5] });
edge('result', 'RUN', 'RPT', { exit: [1, 0.5], entry: [0, 0.5] });
edge('agent', 'OPR', 'GATE', { exit: [1, 0.5], entry: [0, 0.5] });
edge('consume', 'RPT', 'GATE', { exit: [0.1, 1], entry: [1, 0.3] });
edge('instr', 'BAR', 'GATE', { exit: [0, 0.5], entry: [1, 0.7] });
edge('consume', 'EDT', 'OPT', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'RPT', 'OPT', { exit: [0.8, 1], entry: [0.8, 0] });
edge('effect', 'OPT', 'SPC3', { exit: [0.5, 1], entry: [0.5, 0] });

raw('LEG3', S.note, 40, 880, 620, 170, LEGEND('<b>SD3 rule:</b> sheet upload ships to new accounts only after the Eval Report meets the Release Bar. Learner edits never change a prompt by themselves: they enter the Eval Set first.'));
raw('Q3', S.gap, 700, 880, 620, 120, esc('<b>Open</b><br>Q11: The Release Bar numbers.<br>Q12: Do learner edits leave the account for the Eval Set? That needs consent text on the review screen.'));

const p3 = page('SD3 &#8212; Extraction Evaluating', 'opd-sd3', 1620, 1080);

fs.writeFileSync(OUT, `<mxfile host="app.diagrams.net">\n${p0}\n${p1}\n${p2}\n${p3}\n</mxfile>\n`);
console.log('wrote', OUT, fs.statSync(OUT).size, 'bytes');
