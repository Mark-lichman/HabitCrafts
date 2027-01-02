// Generates opm-sheet-extraction.drawio (8 OPDs): a learner adds a study sheet in the app, a
// server function reads it, and its items join the course (plan 2026-12-11 onboarding, draft).
// SD4 to SD6 carry the rulings of plan 2026-12-16 (lessons-and-learning-tree): D5, D8 and D12.
// SD7 draws the unread page, the draft and the retake (plan 2027-01-01 sheet-upload-flow).
// The page cap and the monthly limit live in firebase/sheet_functions/config.js.
// pipeline/jp/tests/test_opm_sync.py binds this file to opm-sheet-extraction.md.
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
  humanZ: 'ellipse;whiteSpace=wrap;html=1;fillColor=#ffe6cc;strokeColor=#1f5fa9;strokeWidth=3;fontSize=12;',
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

raw('F0', S.frame, 330, 40, 1260, 1300, esc('<b>Sheet Adding</b> &#8212; in-zoomed. A learner adds a study sheet, on the phone or the web. Onboarding step 3, and + Add a sheet in Library.'));
raw('SRV0', S.server, 360, 410, 700, 300, esc('<b>Server</b>: the extractMaterial Cloud Function'));

node('LRN', S.ctrl, 60, 90, 230, 50, 'Learner', 'a new account, or Mark');
node('SHEET', S.obj, 60, 200, 230, 90, 'Study Sheet', 'a photo, a picture file or a PDF|shape: text, table, picture table,|image or sheet (lesson extraction SD3)');
node('SMP', S.store, 60, 330, 230, 90, 'Sample Sheets', 'samples/jp/{sampleId}|read-only, any signed-in learner|Mari&#39;s sheets, with her permission');
node('KANA', S.store, 60, 470, 230, 90, 'Starter Course', 'built-in items: hiragana, katakana|for &#34;I am new to Japanese&#34;|samples/jp/starter');

node('CAP', S.human, 380, 80, 300, 70, 'Sheet Capturing', 'Take a photo or Choose a file|each picture is cropped, a PDF is not');
node('SPK', S.human, 720, 80, 300, 70, 'Sample Picking', 'No sheet yet? Try a sample');
node('UPL', S.det, 380, 200, 300, 70, 'Sheet Uploading', 'the app writes the file, then the job|size and page limits checked first');
node('SFL', S.store, 720, 190, 300, 90, 'Sheet File', 'Storage: users/{uid}/sheets/{sheetId}/|the upload, kept for the page picture at review');
node('JOB', S.objTop, 1080, 180, 470, 200, 'Sheet Job', 'users/{uid}/jp_sheet_jobs/{sheetId}|stage ' + dot + 'progress ' + dot + 'reason ' + dot + 'attempts ' + dot + 'cost');
node('J1', S.state, 1095, 270, 105, 30, 'queued', '');
node('J2', S.state, 1210, 270, 105, 30, 'reading', '');
node('J3', S.state, 1325, 270, 110, 30, 'needs review', '');
node('J4', S.state, 1445, 270, 95, 30, 'added', '');
node('J5', S.state, 1095, 315, 105, 30, 'failed', '');
node('J6', S.state, 1210, 315, 125, 30, 'over the limit', '');

node('CGD', S.det, 390, 450, 300, 80, 'Cost Guarding', 'App Check token ' + dot + 'pages and uploads a day|the monthly limit: config.js in|firebase/sheet_functions');
node('LED', S.store, 730, 440, 300, 90, 'Usage Ledger', 'users/{uid}/jp_usage/{yyyy-mm}|pages, calls and cost per account');
node('SEX', S.lmZ, 390, 590, 300, 90, 'Sheet Extracting', 'read the pages, type the items|in-zoomed in OPD SD1');
node('FND', S.objTop, 730, 580, 300, 110, 'Found Items', 'each item: kind ' + dot + 'fields ' + dot + 'confidence|source: page and part on the sheet|state: needs review');

node('REV', S.humanZ, 380, 760, 300, 80, 'Item Reviewing', 'fix or remove a line, retake an unread page,|Looks right ' + dot + 'in-zoomed in SD7');
node('ADD', S.det, 720, 760, 300, 80, 'Item Adding', 'one batch on Looks right|the job changes to added');
node('LIT', S.store, 1080, 750, 470, 100, 'Learner Items', 'users/{uid}/jp_items/{itemId}|private to the account ' + dot + 'provenance: extracted, sample or starter|synced to the phone and the web live (opm-goals SD2)');

node('CMG', S.det, 380, 900, 300, 80, 'Catalog Merging', 'Course + Learner Items + Starter Course|one id space, duplicates joined');
node('CRS', S.obj, 720, 900, 300, 70, 'Course', 'uploaded by the course pipeline|(optional: a new account has none)');
node('CAT', S.obj, 1080, 900, 470, 70, 'Lesson Catalog', 'every item the account can study|grouped by sheet, for the starter tree and Library');
node('STB', S.detZ, 380, 1040, 300, 80, 'Starter Tree Building', 'the sheet&#39;s items become the first skill|opm-goals SD1');
node('PLN', S.det, 720, 1040, 300, 80, 'Planning', 'no New until a first lesson answer:|the home lesson card is the way in|lesson extraction SD5 (#322)');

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
edge('instr', 'SFL', 'REV', { exit: [0, 0.8], entry: [1, 0.3], pts: [[710, 262], [710, 784]] });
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

raw('LEG0', S.note, 40, 1370, 600, 190, LEGEND('<b>SD rule:</b> no item reaches the catalog before the learner taps Looks right. A failed or over-the-limit job keeps the Sheet File and offers Try again. The learner can leave the screen while the job runs.'));
raw('Q0', S.gap, 680, 1370, 600, 150, esc('<b>Open</b><br>Q1: Does a sample copy into Learner Items (shown), or does the catalog read Sample Sheets in place?<br>Q2: The daily limits: pages a day, uploads a day.<br>Q3: Does Item Adding also write the sheet as a Library entry, or does Library read Learner Items grouped by sheetId?'));

node('GLK', S.detZ, 380, 1180, 300, 80, 'Goal Linking', 'connect the sheet to a goal|find the gaps ' + dot + 'in-zoomed in SD5');
node('LBD', S.detZ, 720, 1180, 260, 80, 'Lesson Building', 'map items to skills, cut into lessons|voices ' + dot + 'tries ' + dot + 'in-zoomed in SD4');
node('LSN0', S.obj, 1010, 1185, 190, 70, 'Lessons', 'cut from each sheet');
node('DCH', S.detZ, 1240, 1180, 300, 80, 'Daily Choosing', 'home: one lesson suggestion|and the daily practice ' + dot + 'SD6');
edge('invoke', 'REV', 'GLK', { exit: [0, 0.8], entry: [0, 0.5], pts: [[355, 824], [355, 1220]], label: 'Looks right' });
edge('instr', 'CAT', 'LBD', { exit: [0.8, 1], entry: [0.5, 0], pts: [[1456, 1130], [850, 1130]] });
edge('result', 'LBD', 'LSN0', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'LSN0', 'DCH', { exit: [1, 0.5], entry: [0, 0.5] });

const p0 = page('SD &#8212; Sheet Adding', 'opd-sd', 1620, 1600);

/* ═══════════════════════ SD1 — Sheet Extracting ═══════════════════════ */
// The in-zoom of Sheet Extracting: the extractMaterial Cloud Function. Each stage reads one object
// and writes one object (the asynchrony rule of opm-lesson-extraction), so a stage can retry alone.

raw('F1', S.frame, 330, 40, 1280, 1380, esc('<b>SD1 &#8212; Sheet Extracting</b> &#8212; in-zoomed. All on the server. Each stage writes its output to the job, so a retry starts from the last good stage.'));

node('SFL1', S.store, 60, 80, 230, 90, 'Sheet File', 'the cropped pictures, or the PDF');
node('LLM', S.ctrl, 60, 240, 230, 70, 'LLM Engine', 'Claude, with vision|ANTHROPIC_API_KEY in Secret Manager');
node('OCR', S.ctrl, 60, 360, 230, 80, 'OCR Engine', 'Cloud Vision, Japanese|a cross-check, never the only reader');
node('SPEC', S.ctrl, 60, 490, 230, 80, 'Extraction Spec', 'one prompt per shape|the A3 prompt from the extraction lab');
node('TAX', S.ctrl, 60, 620, 230, 70, 'Item Taxonomy', 'kinds and fields, in-zoomed in SD2');
node('CRS1', S.obj, 60, 740, 230, 70, 'Course + Learner Items', 'for duplicates');
node('CONJ', S.ctrl, 60, 860, 230, 70, 'Conjugation Engine', 'plain code (lesson extraction SD3)');

node('PRN', S.det, 380, 80, 300, 80, 'Page Rendering', 'a page image per page, and the PDF text layer|page cap: PAGE_CAP in config.js|(firebase/sheet_functions)');
node('PGS', S.obj, 720, 80, 360, 80, 'Rendered Pages', 'page image ' + dot + 'text layer (or none)|page count ' + dot + 'size');

node('SCL', S.lm, 380, 210, 300, 80, 'Sheet Classifying', 'one call on page 1');
node('PRF', S.objTop, 720, 200, 360, 120, 'Sheet Profile', 'subject ' + dot + 'shape ' + dot + 'script (kana, kanji, romaji)|level guess ' + dot + 'topic ' + dot + 'confidence');
node('PF1', S.state, 735, 280, 100, 28, 'Japanese', '');
node('PF2', S.state, 845, 280, 110, 28, 'not Japanese', '');
node('PF3', S.state, 965, 280, 100, 28, 'unclear', '');

node('TRN', S.lm, 380, 380, 300, 90, 'Transcribing', 'the model reads each page image;|OCR reads it too; cells that differ|are flagged for review');
node('CPG', S.obj, 720, 380, 360, 90, 'Canonical Page', 'text blocks in reading order ' + dot + 'tables as cells|furigana kept beside its word|each block: page and box ' + dot + 'agreement');

node('UNR', S.objTop, 1180, 180, 400, 110, 'Unread Pages', 'page number ' + dot + 'reason ' + dot + 'source|the server cannot open it: damaged, too large|the model cannot read it: blurry, too small, unclear|the good pages go on (plan 2027-01-01, PIN-39)');

node('ROM', S.det, 380, 520, 300, 70, 'Romaji Converting', 'only when the script is romaji (L1-roma.pdf)|romaji to kana by table, then checked');

node('MIN', S.lm, 380, 640, 300, 90, 'Item Mining', 'the lean contract: copy what the page prints|the shape picks the prompt');
node('RIT', S.obj, 720, 640, 360, 90, 'Raw Items', 'the lean records of the sheet|their fields and values: the module|docstring of pipeline/jp/lean.py');

node('TYP', S.lm, 380, 790, 300, 80, 'Item Typing', 'kind and fields from the taxonomy|level ' + dot + 'uses ' + dot + 'meaning in English');
node('TIT', S.obj, 720, 790, 360, 80, 'Typed Items', 'kind ' + dot + 'surface ' + dot + 'reading ' + dot + 'meaning|examples ' + dot + 'level ' + dot + 'uses ' + dot + 'source');

node('VAL', S.det, 380, 930, 300, 90, 'Validating', 'no model: kana and ruby check ' + dot + 'fields|duplicates in the course ' + dot + 'a verb pair|or form the engine cannot make');
node('VRS', S.obj, 720, 930, 360, 90, 'Validation Result', 'per item: pass, fix, or drop|with the reason ' + dot + 'duplicate of (id)');

node('ASM', S.det, 380, 1080, 300, 80, 'Assembling', 'Typed Items + Validation Result|low confidence items marked');
node('FND1', S.objTop, 720, 1070, 360, 100, 'Found Items', 'state: needs review|confidence per item ' + dot + 'the part of each item');
node('JOB1', S.objTop, 1180, 1070, 400, 120, 'Sheet Job', 'every stage writes its stage and progress');
node('JB1', S.state, 1195, 1140, 110, 28, 'needs review', '');
node('JB2', S.state, 1315, 1140, 80, 28, 'failed', '');

edge('consume', 'SFL1', 'PRN', { exit: [1, 0.5], entry: [0, 0.5] });
edge('result', 'PRN', 'PGS', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'PRN', 'SCL', { exit: [0.5, 1], entry: [0.5, 0] });
edge('instr', 'PGS', 'SCL', { exit: [0.2, 1], entry: [1, 0.3], pts: [[792, 190], [700, 190], [700, 234]] });
edge('instr', 'LLM', 'SCL', { exit: [1, 0.3], entry: [0, 0.5], pts: [[340, 261], [340, 250]] });
edge('result', 'SCL', 'PRF', { exit: [1, 0.6], entry: [0, 0.4] });
edge('invoke', 'SCL', 'TRN', { exit: [0.5, 1], entry: [0.5, 0], label: 'any subject' });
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
edge('result', 'PRN', 'UNR', { exit: [0.7, 0], entry: [0.5, 0], pts: [[590, 70], [1380, 70]], label: 'cannot open' });
edge('result', 'TRN', 'UNR', { exit: [0.8, 0], entry: [0.5, 1], pts: [[620, 350], [1380, 350]], label: 'cannot read' });
edge('instr', 'UNR', 'ASM', { exit: [0.9, 1], entry: [1, 0.1], pts: [[1540, 1040], [710, 1040], [710, 1088]] });
// A sheet in another subject goes on: the sheet waits for its subject (plan 2026-12-26, PIN-13).
edge('effect', 'SCL', 'JOB1', { exit: [0, 0.8], entry: [1, 0.5], pts: [[350, 274], [350, 1230], [1600, 1230], [1600, 1130]], label: 'subject: not Japanese goes on|and waits for its subject' });

raw('LEG1', S.note, 40, 1450, 620, 200, LEGEND('<b>SD1 rule:</b> OCR narrows the review, it never replaces it. Every item names its part of the page, and each part has one box, so the review screen shows the page picture with the items under it (plan 2027-01-01, PIN-5). A sheet past the page cap is cut to the cap, and the learner is told. A sheet with no readable page still goes to needs review (plan 2027-01-01, PIN-35).'));
raw('Q1', S.gap, 700, 1450, 620, 200, esc('<b>Open</b><br>Q4: OCR Engine: Cloud Vision as a cross-check (shown), Claude vision alone, or Windows OCR offline only?<br>Q5: The model per stage: one strong model for Transcribing and Item Mining, a cheaper one for Classifying and Typing?<br>Q6: Does Romaji Converting keep the romaji as an accepted answer?<br>Q7: The A3 prompt scored 0.99 on Minna slides only. A table prompt for sheets like Mari&#39;s needs its own eval first.'));

const p1 = page('SD1 &#8212; Sheet Extracting', 'opd-sd1', 1640, 1690);

/* ═══════════════════════ SD2 — Item Taxonomy ═══════════════════════ */
// The kinds an item can be. A general layer (any subject) and the Japanese kinds under it, so a
// later subject adds its own kinds under the same general ones. Today only Japanese runs.

raw('F2', S.frame, 330, 40, 1280, 1120, esc('<b>SD2 &#8212; Item Taxonomy</b> &#8212; general kinds on top, Japanese kinds under them. Today only Japanese runs.'));

node('SUBJ', S.objTop, 380, 90, 260, 70, 'Subject', 'Japanese (today) ' + dot + 'a later subject');
node('MAT', S.objTop, 680, 90, 260, 70, 'Material', 'a study sheet, a sample, the starter course');
node('ITM', S.objTop, 980, 60, 560, 220, 'Item', 'kind ' + dot + 'surface ' + dot + 'reading ' + dot + 'meaning (English)|examples: spaced phrases with 漢字{かな}, English, speaker|key (a pattern&#39;s particle or ending) ' + dot + 'marked cells (a table)|level (framework: value, JLPT N5) ' + dot + 'uses ' + dot + 'topic|source: material, page, part ' + dot + 'confidence|provenance: course, extracted, sample, starter|formats: pick, hear, say, write (from the kind)');
node('SKL', S.objTop, 380, 200, 260, 70, 'Skill', 'a core skill, a small goal|or a sheet skill ' + dot + 'one subject');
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
node('J10', S.obj, 620, 700, 220, 50, 'Phrase', 'new: a set line or a ○○ frame');
node('J5', S.obj, 860, 520, 220, 80, 'Verb Pair', 'transitive and intransitive|catalog type verb_pair');
node('J6', S.obj, 860, 620, 220, 70, 'Reference Table', 'numbers, dates, counters');
node('J7', S.obj, 1100, 520, 220, 80, 'Conjugation', 'a verb&#39;s forms|catalog type conjugation');
node('J8', S.obj, 1340, 520, 220, 80, 'Kana', 'hiragana, katakana|new: the starter course');
node('J9', S.obj, 1340, 620, 220, 70, 'Kanji', 'from kanji_n5_n4.json|waits until the course has kanji');

edge('part', 'SUBJ', 'MAT', { exit: [1, 0.5], entry: [0, 0.5] });
edge('part', 'MAT', 'ITM', { exit: [1, 0.5], entry: [0, 0.4] });
edge('part', 'SKL', 'ITM', { exit: [0.5, 1], entry: [0.3, 1], pts: [[510, 300], [1148, 300]], label: 'groups' });
edge('part', 'GOL', 'SKL', { exit: [0, 0.5], entry: [1, 0.5] });
[['G1', 'J1'], ['G1', 'J2'], ['G2', 'J3'], ['G2', 'J4'], ['G2', 'J10'], ['G3', 'J5'], ['G3', 'J6'], ['G4', 'J7'], ['G5', 'J8'], ['G5', 'J9']]
  .forEach(([g, j]) => edge('exhibit', g, j, { exit: [0.5, 1], entry: [0.5, 0] }));
node('KND', S.ctrl, 980, 290, 560, 40, 'kind', 'a general kind (row 1) or a Japanese kind (row 2)');

node('FMT', S.det, 380, 770, 300, 80, 'Format Picking', 'plain code: the kind picks the formats|and the card templates');
node('FMO', S.obj, 720, 760, 380, 80, 'Formats', 'Vocabulary: pick, hear, say, write|Grammar Point and Phrase: build, fill the key, say|Table: pick the marked cells ' + dot + 'Kana: pick, hear, write');
node('GRP', S.det, 380, 880, 300, 80, 'Sheet Skill Making', 'one skill per sheet theme|named after the upload&#39;s title');
node('SKO', S.obj, 720, 880, 380, 80, 'Sheet Skill', 'words and kanji under Vocabulary|patterns, sentences, table rows under Grammar|(plan 2026-12-26, PIN-3)');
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

/* ═══════════════════════ SD4 — Lesson Building ═══════════════════════ */
// Round 2 lesson design (2026-12-16): a sheet becomes 10 to 15 minute lessons, and code builds
// every try from the lean records. Skill Mapping reads two rules (plan 2026-12-26): the fixed
// core skills of the Big tree (PIN-18), and the AI sort saved at goal linking, with the sheet
// skill for the rest (PIN-3). A lesson takes the skill most of its items share (D2).

raw('F4', S.frame, 330, 40, 1260, 1340, esc('<b>SD4 &#8212; Lesson Building</b> &#8212; in-zoomed. Our own code: Skill Mapping reads the core skills and the sort saved at goal linking, and every try comes from the records Item Mining wrote.'));

node('LIT4', S.store, 60, 90, 230, 90, 'Learner Items', 'users/{uid}/jp_items/{itemId}|the lean records, after Looks right');
node('CSK', S.ctrl, 60, 195, 230, 80, 'Core Skills', 'the Big tree, fixed|Words ' + dot + 'Kanji ' + dot + 'Grammar|Listening ' + dot + 'Conversation');
node('SRT', S.store, 60, 290, 230, 75, 'Skill Sort', 'field skillOf, beside goalIds|saved at goal linking (SD5)');
node('SKM', S.det, 380, 90, 300, 90, 'Skill Mapping', 'Big tree: a core skill by the item&#39;s kind|Little tree: the small goal the sort|named, else the sheet skill');
node('SKL', S.store, 720, 80, 400, 130, 'Skill Links', 'each item carries its skill|a lesson takes the skill most of its|items share (plan 2026-12-26, D2)');
node('SPR', S.det, 1180, 100, 300, 80, 'Sheet Skill Making', 'SD2: the sheet skill for items|the sort put under no small goal');
node('BUD', S.ctrl, 60, 390, 230, 90, 'Time Budget', 'new card 30 s ' + dot + 'try 25 s|pattern card 2 min ' + dot + 'check 30 s|a lesson: 10 to 15 min');
node('CAST', S.ctrl, 60, 540, 230, 90, 'Cast', 'role to Azure voice:|Ken, Yuki, Sato, Tom, Hana|staff and you from speaker');
node('TTS', S.ctrl, 60, 680, 230, 60, 'Azure Speech', 'text to speech ' + dot + 'scores Say');
node('ENG', S.ctrl, 60, 790, 230, 60, 'Conjugation Engine', 'checks forms (opm-lesson-extraction)');

node('SPL', S.det, 380, 250, 300, 90, 'Lesson Splitting', 'cut by the time budget|in the sheet&#39;s order' + dot + 'one general kind leads');
node('LSN', S.store, 720, 240, 400, 130, 'Lessons', 'users/{uid}/jp_lessons/{lessonId}|sheet ' + dot + 'skill ' + dot + 'order ' + dot + 'items ' + dot + 'minutes ' + dot + 'type|first run done: yes or no|lesson pill fill: its items&#39; Learning ticks (plan 2026-12-16, D5)');
node('AUD', S.det, 380, 400, 300, 90, 'Audio Rendering', 'once per item and example, async|retries from the job ' + dot + 'a slow copy too');
node('AFL', S.store, 720, 400, 400, 80, 'Audio Files', 'Storage: users/{uid}/audio/{hash}.mp3|replays cost nothing');

node('TRB', S.det, 380, 560, 300, 130, 'Try Building', 'on the device, at lesson start|tiles: split the example at its spaces|kana: from the braces ' + dot + 'romaji: from kana|choices: same-lesson items, the key&#39;s particle set|picture: the sheet&#39;s own, when it has one');
node('TRY', S.objTop, 720, 550, 400, 180, 'Tries', 'new card ' + dot + 'pick ' + dot + 'hear and pick|build with tiles ' + dot + 'fill the key ' + dot + 'say|pick the reading (a kanji, in place of say)|pick the correction ' + dot + 'pick the marked cell (a table)|role-play (a line with a speaker)|the rule card for each pattern|no sheet picture: the word large on the new card,|English choices in hear and pick (plan 2026-12-16, D8)');

node('LRN4', S.ctrl, 60, 920, 230, 50, 'Learner', '');
node('RUNL', S.human, 380, 760, 300, 90, 'Lesson Running', 'new card, then tries ' + dot + 'a misses round|the rule card one tap away');
node('LRUN', S.objTop, 720, 750, 400, 110, 'Lesson Run', 'run: first or repeat|answers ' + dot + 'help used per try');
node('LR1', S.state, 735, 810, 120, 30, 'first run', '');
node('LR2', S.state, 865, 810, 120, 30, 'repeat', '');

node('TJD', S.det, 380, 920, 300, 100, 'Tick Judging', 'first run only: right without help,|once per format per day earns a tick|a repeat earns nothing');
node('SREC', S.store, 720, 920, 400, 100, 'Study Record', 'answers and ticks (opm-goals SD2)|Not met ' + dot + 'Learning ' + dot + 'left Learning ' + dot + 'Mastered');
node('TPN', S.objTop, 1150, 910, 410, 110, 'Tree Panel', 'the live tree: lesson pill, items, gains|wide screen: beside the session|phone: a tree button opens it as a sheet|(plan 2026-12-16, D12)');

edge('instr', 'LIT4', 'SKM', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'CSK', 'SKM', { exit: [1, 0.5], entry: [0, 0.7], pts: [[320, 235], [320, 153]] });
edge('instr', 'SRT', 'SKM', { exit: [1, 0.5], entry: [0, 0.9], pts: [[330, 327], [330, 171]] });
edge('result', 'SKM', 'SKL', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'SKM', 'SPR', { exit: [0.5, 0], entry: [0.5, 0], pts: [[530, 66], [1330, 66]], label: 'no small goal' });
edge('instr', 'SKL', 'SPL', { exit: [0.1, 1], entry: [1, 0.2], pts: [[760, 228], [700, 228], [700, 268]] });
edge('instr', 'BUD', 'SPL', { exit: [1, 0.3], entry: [0, 0.8], pts: [[340, 417], [340, 322]] });
edge('result', 'SPL', 'LSN', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'SPL', 'AUD', { exit: [0.5, 1], entry: [0.5, 0], label: 'lessons saved' });
edge('instr', 'CAST', 'AUD', { exit: [1, 0.3], entry: [0, 0.7] });
edge('instr', 'TTS', 'AUD', { exit: [1, 0.5], entry: [0.1, 0.9], pts: [[350, 710], [350, 481]] });
edge('result', 'AUD', 'AFL', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'LSN', 'TRB', { exit: [0.1, 1], entry: [1, 0.2], pts: [[760, 385], [700, 385], [700, 586]] });
edge('instr', 'AFL', 'TRB', { exit: [0.1, 1], entry: [1, 0.5], pts: [[760, 520], [705, 520], [705, 625]] });
edge('instr', 'ENG', 'TRB', { exit: [1, 0.5], entry: [0, 0.8], pts: [[340, 820], [340, 664]] });
edge('result', 'TRB', 'TRY', { exit: [1, 0.6], entry: [0, 0.5] });
edge('consume', 'TRY', 'RUNL', { exit: [0.1, 1], entry: [1, 0.3], pts: [[760, 735], [700, 735], [700, 787]] });
edge('agent', 'LRN4', 'RUNL', { exit: [0.5, 0], entry: [0, 0.5], pts: [[175, 805]] });
edge('result', 'RUNL', 'LRUN', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'RUNL', 'TJD', { exit: [0.5, 1], entry: [0.5, 0], label: 'each answer' });
edge('instr', 'LRUN', 'TJD', { exit: [0.1, 1], entry: [1, 0.3], pts: [[760, 890], [700, 890], [700, 950]] });
edge('effect', 'TJD', 'SREC', { exit: [1, 0.5], entry: [0, 0.5] });
edge('effect', 'TJD', 'TPN', { exit: [0.5, 1], entry: [0.5, 1], pts: [[530, 1060], [1355, 1060]], label: 'after each answer' });

raw('LEG4', S.note, 40, 1400, 620, 240, LEGEND('<b>SD4 rules:</b> a lesson takes 10 to 15 minutes. Its first run earns Learning ticks by the pathway rules. A repeat changes no tick and no check. Nothing in a lesson counts toward Mastered. Opening the rule card during a try is help, so that try earns no tick. A lesson pill fills by its items&#39; Learning ticks, and a skill pill by its grown items (plan 2026-12-16, D5). Grown means Young tree or further, in the stage names stageName() returns (plan 2026-12-30, PIN-8). On the Big tree an item joins a fixed core skill by its kind (plan 2026-12-26, PIN-18). On the Little tree it joins the small goal the AI sort named at goal linking, or the sheet skill (plan 2026-12-26, PIN-3). A course item that matches no small goal joins no sheet skill and does not vote (plan 2026-12-26, D3). A lesson takes the skill most of its items share (plan 2026-12-26, D2).'));
raw('Q4', S.gap, 700, 1400, 620, 170, esc('<b>Open</b><br>Q13: Lesson Splitting by the time budget only, or also at the sheet&#39;s own section breaks?<br>Q14: Audio Rendering on the server after Looks right (shown), or on the device at first play?<br>Q15: The Cast voices, and the cost bar for Azure text to speech.'));

const p4 = page('SD4 &#8212; Lesson Building', 'opd-sd4', 1620, 1660);

/* ═══════════════════════ SD5 — Goal Linking ═══════════════════════ */
// Rulings 2026-12-16: a goal's skills come from uploaded sheets, a new sheet offers to connect to
// a goal, a goal with no sheet is a gap, and a goal item on no sheet becomes a new lesson.

raw('F5', S.frame, 330, 40, 1260, 1000, esc('<b>SD5 &#8212; Goal Linking</b> &#8212; in-zoomed. A sheet joins a goal, and a goal without sheets shows its gap.'));

node('LRN5', S.ctrl, 60, 90, 230, 50, 'Learner', '');
node('FND5', S.obj, 60, 190, 230, 70, 'Found Items', 'after Looks right');
node('GOL5', S.store, 60, 320, 230, 90, 'Small Goals', 'users/{uid}/jp_goals|can-do ' + dot + 'tools ' + dot + 'gate ' + dot + 'roots');

node('GCN', S.human, 380, 90, 300, 80, 'Goal Connecting', '&#34;Use this sheet for a goal?&#34;|a skill, a big goal, or not now');
node('SGL', S.objTop, 720, 80, 400, 90, 'Sheet Link', 'users/{uid}/jp_materials/{id}|field goalIds: goal ids ' + dot + 'or none');
node('TMT', S.det, 380, 230, 300, 90, 'Tool Matching', 'a goal tool meets a sheet item|by kana, then by meaning');
node('TLK', S.obj, 720, 240, 400, 70, 'Tool Links', 'tool to item ' + dot + 'item to its lesson');
node('SKP', S.lm, 380, 380, 300, 80, 'Skill Sorting', 'on Link, Japanese only: a small goal|per item, or none (the sheet skill)');
node('SRT5', S.objTop, 720, 380, 340, 80, 'Skill Sort', 'field skillOf, beside goalIds|a failed or slow sort: every item|in the sheet skill (plan 2026-12-26, PIN-3)');
node('GAP', S.det, 380, 520, 300, 90, 'Gap Finding', 'a small goal with no sheet|a tool that matches no item');
node('GPS', S.objTop, 720, 520, 400, 90, 'Gaps', 'shown on the goal tree|&#34;No sheet yet for Food talk&#34;');
node('GFL', S.human, 380, 680, 300, 80, 'Gap Filling', 'add a sheet (Sheet Capturing)|or make a lesson from the tools');
node('LMK', S.lm, 380, 820, 300, 90, 'Lesson Making', 'writes a short sheet for the tools:|words, examples, one pattern');
node('GSH', S.objTop, 720, 820, 400, 90, 'Made Sheet', 'provenance: made ' + dot + 'the lean records|goes to Item Reviewing like an upload');
node('REV5', S.human, 380, 950, 300, 70, 'Item Reviewing', 'the made sheet, like an upload (SD)');

edge('agent', 'LRN5', 'GCN', { exit: [1, 0.5], entry: [0, 0.4] });
edge('instr', 'FND5', 'GCN', { exit: [1, 0.3], entry: [0, 0.8], pts: [[340, 211], [340, 154]] });
edge('instr', 'GOL5', 'GCN', { exit: [1, 0.2], entry: [0.2, 1], pts: [[350, 338], [350, 200], [440, 200]] });
edge('result', 'GCN', 'SGL', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'GCN', 'TMT', { exit: [0.5, 1], entry: [0.5, 0], label: 'a goal picked' });
edge('result', 'TMT', 'TLK', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'TMT', 'SKP', { exit: [0.5, 1], entry: [0.5, 0], label: 'Link' });
edge('result', 'SKP', 'SRT5', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'FND5', 'SKP', { exit: [1, 0.7], entry: [0, 0.25], pts: [[375, 239], [375, 400]] });
edge('instr', 'GOL5', 'SKP', { exit: [1, 0.6], entry: [0, 0.75], pts: [[365, 374], [365, 440]] });
edge('instr', 'GOL5', 'GAP', { exit: [1, 0.8], entry: [0, 0.5], pts: [[330, 392], [330, 565]] });
edge('instr', 'SGL', 'GAP', { exit: [0.9, 1], entry: [1, 0.2], pts: [[1080, 480], [700, 480], [700, 538]] });
edge('result', 'GAP', 'GPS', { exit: [1, 0.5], entry: [0, 0.5] });
edge('consume', 'GPS', 'GFL', { exit: [0.1, 1], entry: [1, 0.5], pts: [[760, 720]] });
edge('agent', 'LRN5', 'GFL', { exit: [0, 0.5], entry: [0, 0.5], pts: [[40, 115], [40, 720]] });
edge('invoke', 'GFL', 'LMK', { exit: [0.5, 1], entry: [0.5, 0], label: 'Make a lesson' });
edge('result', 'LMK', 'GSH', { exit: [1, 0.5], entry: [0, 0.5] });
edge('consume', 'GSH', 'REV5', { exit: [0.1, 1], entry: [1, 0.5], pts: [[760, 985]] });
edge('agent', 'LRN5', 'REV5', { exit: [0, 0.5], entry: [0, 0.5], pts: [[40, 115], [40, 985]] });

raw('LEG5', S.note, 40, 1070, 620, 190, LEGEND('<b>SD5 rules:</b> a new sheet offers a goal before it joins the course, and Not now is fine. A goal with no sheet shows as a gap, never as an error. A goal item on no sheet becomes a lesson and starts the Learning pathway: it never goes straight to practice. A made sheet is reviewed like an upload.'));
raw('Q5', S.gap, 700, 1070, 620, 140, esc('<b>Open</b><br>Q16: Does Lesson Making ship in the first release, or does a gap only ask for a sheet?<br>Q17: Tool Matching: by kana only, or by meaning too, with the learner confirming?'));

const p5 = page('SD5 &#8212; Goal Linking', 'opd-sd5', 1620, 1280);

/* ═══════════════════════ SD6 — Daily Choosing ═══════════════════════ */
// Home shows the daily practice and one lesson suggestion. The 8 new items a day is a floor for
// encouragement only: never a cap, never a hard floor.

raw('F6', S.frame, 330, 40, 1260, 820, esc('<b>SD6 &#8212; Daily Choosing</b> &#8212; in-zoomed. Home offers practice and one lesson.'));

node('SR6', S.store, 60, 90, 230, 90, 'Study Record', 'ticks ' + dot + 'checks ' + dot + 'item states');
node('LS6', S.store, 60, 230, 230, 80, 'Lessons', 'first run done or not ' + dot + 'added on');
node('GO6', S.store, 60, 360, 230, 80, 'Small Goals', 'due days ' + dot + 'active or not');
node('LRN6', S.ctrl, 60, 500, 230, 50, 'Learner', '');

node('PPL', S.det, 380, 90, 300, 100, 'Practice Planning', 'mostly old items: repair, checks,|Learning, keep sharp|new only from unfinished recent lessons');
node('DPR', S.objTop, 720, 90, 400, 90, 'Daily Practice', 'aims at 12 min, stops at 15|the only place for surprise checks');
node('LSG', S.det, 380, 240, 300, 100, 'Lesson Suggesting', 'one unfinished lesson: the active skill|nearest its due day, newest sheet first|a gap suggests a sheet instead');
node('DSG', S.objTop, 720, 250, 400, 80, 'Daily Suggestion', 'one lesson ' + dot + 'its minutes ' + dot + 'its skill');
node('ENC', S.det, 380, 390, 300, 90, 'Encouraging', 'new items met today against 8|a nudge only: never a cap or a gate');
node('NDG', S.obj, 720, 400, 400, 70, 'Nudge', '&#34;3 new today. A lesson adds 6.&#34;');
node('TDC', S.human, 380, 540, 300, 80, 'Today Choosing', 'practice, the lesson, or both|in any order');
node('HOME', S.objTop, 720, 540, 400, 80, 'Home', 'the practice card and the lesson card|side by side');

edge('instr', 'SR6', 'PPL', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'LS6', 'PPL', { exit: [1, 0.2], entry: [0.1, 0.9], pts: [[340, 246], [340, 180]] });
edge('result', 'PPL', 'DPR', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'LS6', 'LSG', { exit: [1, 0.6], entry: [0, 0.5], pts: [[350, 278], [350, 290]] });
edge('instr', 'GO6', 'LSG', { exit: [1, 0.3], entry: [0.2, 1], pts: [[440, 384]] });
edge('result', 'LSG', 'DSG', { exit: [1, 0.5], entry: [0, 0.5] });
edge('instr', 'SR6', 'ENC', { exit: [0.5, 1], entry: [0, 0.5], pts: [[175, 200], [320, 200], [320, 435]] });
edge('result', 'ENC', 'NDG', { exit: [1, 0.5], entry: [0, 0.5] });
edge('agent', 'LRN6', 'TDC', { exit: [1, 0.5], entry: [0, 0.5], pts: [[340, 525], [340, 580]] });
edge('instr', 'DPR', 'TDC', { exit: [0.95, 1], entry: [1, 0.2], pts: [[1100, 200], [1140, 200], [1140, 500], [700, 500], [700, 556]] });
edge('instr', 'DSG', 'TDC', { exit: [0.9, 1], entry: [1, 0.5], pts: [[1080, 360], [1130, 360], [1130, 510], [710, 510], [710, 580]] });
edge('result', 'TDC', 'HOME', { exit: [1, 0.5], entry: [0, 0.5] });

raw('LEG6', S.note, 40, 890, 620, 170, LEGEND('<b>SD6 rules:</b> daily practice sits on the Mastery pathway, a lesson on the Learning pathway. Home always offers both. 8 new items a day is encouragement, not a limit.'));
raw('Q6', S.gap, 700, 890, 620, 130, esc('<b>Open</b><br>Q18: Does a finished practice raise the lesson card, or keep both cards equal?<br>Q19: Is the nudge daily, or a weekly count?'));

const p6 = page('SD6 &#8212; Daily Choosing', 'opd-sd6', 1620, 1100);

/* ═══════════════════════ SD7 — Item Reviewing ═══════════════════════ */
// The learner checks the sheet page by page. An unread page costs one retake, not the whole sheet
// (plan 2027-01-01 sheet-upload-flow).

raw('F7', S.frame, 330, 40, 1260, 1040, esc('<b>SD7 &#8212; Item Reviewing</b> &#8212; in-zoomed. Check each page beside its picture, and retake a page the app did not read.'));
raw('SRV7', S.server, 360, 580, 780, 320, esc('<b>Server</b>: rereadSheetPage'));

node('LRN7', S.ctrl, 60, 90, 230, 50, 'Learner', '');
node('FND7', S.obj, 60, 190, 230, 100, 'Found Items', 'the items of each page, by part');
node('SFL7', S.store, 60, 340, 230, 90, 'Sheet File', 'the picture of each page|read from the upload');
node('UNR7', S.obj, 60, 520, 230, 100, 'Unread Pages', 'page number ' + dot + 'reason ' + dot + 'source');
node('LLM7', S.ctrl, 60, 795, 230, 70, 'LLM Engine', 'the same reader as SD1');

node('PCK', S.human, 380, 90, 300, 100, 'Page Checking', 'one page at a time, items under its picture|Fix ' + dot + 'Remove ' + dot + 'Check this pair');
node('DRF', S.store, 720, 90, 400, 100, 'Draft', 'users/{uid}/sheets/{sheetId}/draft.json|the learner&#39;s fixes, private to the account|survives a retake and an app close');
node('SSV', S.human, 380, 250, 300, 100, 'Sheet Saving', 'Looks right: the good pages are saved|off while the app reads a page again');
node('ADD7', S.det, 720, 250, 190, 100, 'Item Adding', 'drawn in SD');
node('GLK7', S.detZ, 930, 250, 190, 100, 'Goal Linking', 'in-zoomed in SD5');
node('FPC', S.human, 380, 430, 300, 100, 'Failed Page Choosing', 'a new photo, another file,|or Leave page out');
node('RTF', S.store, 720, 430, 400, 100, 'Retake File', 'retakes/ in the sheet folder|a new photo or file for one unread page|a picture is cropped first');
node('RGD', S.det, 380, 620, 300, 100, 'Retake Guarding', 'checks the page and the file|reserves one of the 2 free retakes');
node('RCT', S.store, 720, 620, 400, 100, 'Retake Count', 'users/{uid}/jp_usage/sheet-{sheetId}|no client writes it ' + dot + 'outside the monthly limit|tries used ' + dot + 'the live read ' + dot + 'last reason and source');
node('RRD', S.lm, 380, 780, 300, 100, 'Page Rereading', 'reads the one page again|counts once the model answers');
node('PRS', S.store, 720, 780, 400, 100, 'Page Result', 'one file for the one page|its real page number ' + dot + 'the other pages stay');
node('MRG', S.det, 380, 940, 300, 100, 'Page Merging', 'the new items join at the end|every fix in the draft stays');

edge('agent', 'LRN7', 'PCK', { exit: [1, 0.5], entry: [0, 0.25] });
edge('agent', 'LRN7', 'SSV', { exit: [0, 0.5], entry: [0, 0.65], pts: [[40, 115], [40, 315]] });
edge('agent', 'LRN7', 'FPC', { exit: [0, 0.5], entry: [0, 0.5], pts: [[40, 115], [40, 480]] });
edge('instr', 'FND7', 'PCK', { exit: [1, 0.3], entry: [0, 0.7], pts: [[345, 220], [345, 160]] });
edge('instr', 'SFL7', 'PCK', { exit: [1, 0.3], entry: [0, 0.9], pts: [[360, 367], [360, 180]] });
edge('instr', 'RTF', 'PCK', { exit: [0, 0.2], entry: [1, 0.8], pts: [[710, 450], [710, 170]] });
edge('effect', 'PCK', 'DRF', { exit: [1, 0.5], entry: [0, 0.5], label: 'each fix' });
edge('consume', 'FND7', 'SSV', { exit: [1, 0.8], entry: [0, 0.2] });
edge('consume', 'DRF', 'SSV', { exit: [0.1, 1], entry: [1, 0.3], pts: [[760, 220], [700, 220], [700, 280]] });
edge('instr', 'RCT', 'SSV', { exit: [1, 0.5], entry: [1, 0.15], pts: [[1170, 670], [1170, 235], [690, 235], [690, 265]] });
edge('invoke', 'SSV', 'ADD7', { exit: [1, 0.6], entry: [0, 0.6] });
edge('invoke', 'SSV', 'GLK7', { exit: [0.5, 1], entry: [0.5, 1], pts: [[530, 375], [1025, 375]], label: 'Looks right' });
edge('instr', 'UNR7', 'FPC', { exit: [1, 0.2], entry: [0, 0.8], pts: [[345, 540], [345, 510]] });
edge('effect', 'FPC', 'DRF', { exit: [0.8, 0], entry: [1, 0.5], pts: [[620, 400], [1140, 400], [1140, 140]], label: 'Leave page out' });
edge('result', 'FPC', 'RTF', { exit: [1, 0.5], entry: [0, 0.5] });
edge('invoke', 'FPC', 'RGD', { exit: [0.6, 1], entry: [0.6, 0], label: 'a retake' });
edge('instr', 'RTF', 'RGD', { exit: [0.1, 1], entry: [1, 0.3], pts: [[760, 560], [700, 560], [700, 650]] });
edge('instr', 'UNR7', 'RGD', { exit: [1, 0.7], entry: [0, 0.5], pts: [[350, 590], [350, 670]] });
edge('effect', 'RGD', 'RCT', { exit: [1, 0.6], entry: [0, 0.6] });
edge('invoke', 'RGD', 'RRD', { exit: [0.5, 1], entry: [0.5, 0], label: 'a try is left' });
edge('instr', 'RTF', 'RRD', { exit: [1, 0.5], entry: [1, 0.3], pts: [[1155, 480], [1155, 755], [700, 755], [700, 810]] });
edge('instr', 'LLM7', 'RRD', { exit: [1, 0.5], entry: [0, 0.5] });
edge('effect', 'RRD', 'RCT', { exit: [0.9, 0], entry: [0.8, 1], pts: [[650, 740], [1040, 740]], label: 'count it, or give it back' });
edge('result', 'RRD', 'PRS', { exit: [1, 0.6], entry: [0, 0.6] });
edge('invoke', 'RRD', 'MRG', { exit: [0.5, 1], entry: [0.5, 0], label: 'readable' });
edge('instr', 'PRS', 'MRG', { exit: [0.1, 1], entry: [1, 0.3], pts: [[760, 920], [700, 920], [700, 970]] });
edge('effect', 'MRG', 'FND7', { exit: [0, 0.5], entry: [0, 0.5], pts: [[20, 990], [20, 240]] });
edge('effect', 'MRG', 'UNR7', { exit: [0, 0.2], entry: [0, 0.5], pts: [[45, 960], [45, 570]] });

raw('LEG7', S.note, 40, 1110, 620, 250, LEGEND('<b>SD7 rules:</b> the app never guesses at a page it did not read. A retake that is still not readable counts, and a call with no answer does not (plan 2027-01-01, PIN-36). After 5 such calls for one sheet in a day, Retake Guarding refuses more until the next day (plan 2027-01-01, A9). Looks right works while an unread page remains, and it is off while no page is readable (plan 2027-01-01, PIN-35). After Looks right the sheet closes, and a page left out needs a new sheet upload (plan 2027-01-01, PIN-9).'));

const p7 = page('SD7 &#8212; Item Reviewing', 'opd-sd7', 1620, 1370);

fs.writeFileSync(OUT, `<mxfile host="app.diagrams.net">\n${p0}\n${p1}\n${p2}\n${p3}\n${p4}\n${p5}\n${p6}\n${p7}\n</mxfile>\n`);
console.log('wrote', OUT, fs.statSync(OUT).size, 'bytes');
