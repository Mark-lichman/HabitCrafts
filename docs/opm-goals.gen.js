// Generates opm-goals.drawio (3 OPDs): the goal system (plan 2026-12-09 starter tree, Task 9, D4).
// Edit coords here, re-run:
//   node docs/opm-goals.gen.js [out.drawio]
// Every starter tree template process is drawn with tmpl(), which writes the template id from
// lib/quiet_room/goals/starter_tree.dart (StarterTemplate.id) into the cell style as
// opmTemplate=<id>. test/opm_goals_sync_test.dart checks that the committed .drawio is a fresh
// run of this file, that its template ids equal the templates in starter_tree.dart, and that
// every process box has an OPL sentence in docs/opm-goals.md. The objects in the test's readOnly
// set are only read, so every link they draw is 'instr', never 'consume'. Every link but a 'part'
// link has a process at one end: never join two objects with a procedural link.
const fs = require('fs');
const OUT = process.argv[2] || __dirname + '/opm-goals.drawio';

const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const dot = ' &#183; ';
const lbl = (title, detail) =>
  esc(`<b>${title}</b>`) + (detail ? esc('<br><font style="font-size:10px;color:#4d4d4d">') + esc(detail).replace(/\|/g, esc('<br>')) + esc('</font>') : '');

const S = {
  obj:    'rounded=0;whiteSpace=wrap;html=1;fillColor=#d5e8d4;strokeColor=#82b366;strokeWidth=2;fontSize=12;verticalAlign=middle;spacing=4;',
  objTop: 'rounded=0;whiteSpace=wrap;html=1;fillColor=#d5e8d4;strokeColor=#82b366;strokeWidth=2;fontSize=12;verticalAlign=top;spacingTop=6;',
  store:  'shape=cylinder3;boundedY=0.25;whiteSpace=wrap;html=1;fillColor=#e1d5e7;strokeColor=#9673a6;strokeWidth=2;fontSize=12;',
  // A process fill names who runs it: grey is our own code (the app, or the course upload script), orange is the learner.
  det:    'ellipse;whiteSpace=wrap;html=1;fillColor=#f0f0f0;strokeColor=#808080;strokeWidth=2;fontSize=12;',
  detZ:   'ellipse;whiteSpace=wrap;html=1;fillColor=#f0f0f0;strokeColor=#1f5fa9;strokeWidth=3;fontSize=12;',
  human:  'ellipse;whiteSpace=wrap;html=1;fillColor=#ffe6cc;strokeColor=#d79b00;strokeWidth=2;fontSize=12;',
  ctrl:   'rounded=0;whiteSpace=wrap;html=1;fillColor=#fff2cc;strokeColor=#d6b656;strokeWidth=2;fontSize=12;',
  state:  'rounded=1;arcSize=50;whiteSpace=wrap;html=1;fillColor=#ffffff;strokeColor=#82b366;fontSize=11;',
  frame:  'rounded=1;arcSize=4;whiteSpace=wrap;html=1;fillColor=none;strokeColor=#6c8ebf;strokeWidth=2;dashed=1;dashPattern=12 6;verticalAlign=top;fontSize=15;fontStyle=1;spacingTop=6;',
  note:   'text;html=1;whiteSpace=wrap;align=left;verticalAlign=top;fillColor=#f5f5f5;strokeColor=#b3b3b3;fontSize=11;spacing=10;',
};

const E = {
  consume: 'endArrow=block;endFill=1;strokeColor=#333333;',
  result:  'endArrow=block;endFill=1;strokeColor=#333333;',
  instr:   'endArrow=oval;endFill=0;strokeColor=#333333;',
  agent:   'endArrow=oval;endFill=1;strokeColor=#333333;',
  effect:  'startArrow=block;startFill=1;endArrow=block;endFill=1;strokeColor=#333333;',
  part:    'endArrow=none;startArrow=block;startFill=1;startSize=14;strokeColor=#333333;',
  listen:  'endArrow=openThin;endFill=0;strokeColor=#e07b00;strokeWidth=2.5;dashed=1;dashPattern=10 5;',
};

let cells = [];
const node = (id, style, x, y, w, h, title, detail) =>
  cells.push(`<mxCell id="${id}" value="${lbl(title, detail)}" style="${style}" vertex="1" parent="1"><mxGeometry x="${x}" y="${y}" width="${w}" height="${h}" as="geometry"/></mxCell>`);
// A starter tree template process: id is its StarterTemplate.id, title its StarterTemplate.label.
const tmpl = (cellId, id, x, y, w, h, title, detail) =>
  node(cellId, S.det + `opmTemplate=${id};`, x, y, w, h, title, detail);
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
  + '<b style="color:#666">grey ellipse = our own code (the app, or the course upload script)</b> (no server work, no AI call) &#183; '
  + '<b style="color:#b07000">orange ellipse = the learner</b> &#183; thick blue outline = in-zoomed on its own page<br>'
  + '&#8594; solid = consumption / result &#183; &#8596; = effect &#183; &#8212;&#9675; = instrument &#183; &#8212;&#9679; = agent &#183; &#9650; = aggregation (part of)<br>'
  + '<b style="color:#e07b00">&#8212; &#8212;&#8594; orange dashed = a live listener</b> (a snapshot listener: no restart, no resume)'
  + (extra ? '<br>' + extra : ''));

/* ═══════════════════════ SD — Goal Pursuing ═══════════════════════ */

raw('F0', S.frame, 330, 40, 1000, 1060, esc('<b>Goal Pursuing</b> &#8212; in-zoomed (the dashed frame stands for the parent process ellipse). Code: <i>lib/quiet_room/goals/</i>.'));

node('LRN', S.ctrl, 60, 90, 230, 50, 'Learner', 'Mark, on the phone or the web');

node('BIG', S.objTop, 380, 80, 420, 190, 'Big Goal', 'why ' + dot + 'end state ' + dot + 'due day ' + dot + 'check-in weekday ' + dot + 'if-then|pace: practice days a week ' + dot + 'size estimate (both optional)');
node('BG1', S.state, 400, 170, 90, 32, 'active', '');
node('BG2', S.state, 500, 170, 90, 32, 'paused', '');
node('BG3', S.state, 600, 170, 90, 32, 'dropped', '');
node('BG4', S.state, 700, 170, 90, 32, 'complete', '');
node('BGS', S.human, 60, 190, 230, 70, 'Big Goal Setting', 'the why, the end state, the pace');

node('ST0', S.detZ, 380, 320, 300, 80, 'Starter Tree Building', 'four templates|in-zoomed in OPD SD1');
node('SGS', S.human, 720, 320, 260, 80, 'Small Goal Setting', 'one skill at a time, by hand');

node('SG', S.objTop, 380, 450, 600, 200, 'Small Goal (a skill)', 'can-do ' + dot + 'tools (items) ' + dot + 'key phrase ' + dot + '3 success questions|start day ' + dot + 'end day ' + dot + 'milestone day ' + dot + 'if-then');
node('SG1', S.state, 400, 560, 120, 32, 'locked', '');
node('SG2', S.state, 540, 560, 120, 32, 'growing', '');
node('SG3', S.state, 680, 560, 120, 32, 'ready', '');
node('SG4', S.state + 'fillColor=#fff2cc;', 820, 560, 120, 32, 'done', '');
node('GATE', S.obj, 1020, 450, 270, 80, 'Gate', 'the ids of the small goals that|must be done before this one opens');
node('ROOT', S.obj, 1020, 560, 270, 90, 'Roots', 'the core skills it builds:|words ' + dot + 'kanji ' + dot + 'grammar ' + dot + 'listening ' + dot + 'conversation');

node('CRS', S.obj, 60, 470, 230, 70, 'Course', 'the item catalog, by lesson sheet');
node('REC', S.obj, 60, 700, 230, 70, 'Study Record', 'every answer ' + dot + 'whether an item left Learning');

node('SKJ', S.det, 380, 700, 300, 75, 'Skill Status Judging', 'skillStatus in goal_model.dart');
node('SLF', S.human, 720, 700, 260, 75, 'Self-Assessing', '&#34;I did it&#34;, open on a ready skill');
node('ASM', S.obj, 720, 830, 260, 90, 'Self-Assessment', '3 yes or not-yet answers ' + dot + 'help|English ' + dot + 'feeling ' + dot + 'day');

node('LSY', S.detZ, 380, 960, 300, 75, 'Live Syncing', 'goals, course and study record|in-zoomed in OPD SD2');
node('FSG', S.store, 1020, 940, 270, 90, 'Firestore', 'users/{uid}/jp_goals|one document per goal');

edge('agent', 'LRN', 'BGS', { exit: [0.5, 1], entry: [0.5, 0] });
edge('result', 'BGS', 'BIG', { exit: [1, 0.5], entry: [0, 0.6] });
edge('instr', 'BIG', 'ST0', { exit: [0.3, 1], entry: [0.5, 0] });
edge('instr', 'CRS', 'ST0', { exit: [1, 0.3], entry: [0, 0.6], pts: [[330, 491], [330, 368]] });
edge('instr', 'REC', 'ST0', { exit: [0.5, 0], entry: [0.1, 0.8], pts: [[175, 610], [410, 610]] });
edge('result', 'ST0', 'SG', { exit: [0.5, 1], entry: [0.25, 0], label: 'on Save, every kept skill' });
edge('agent', 'LRN', 'SGS', { exit: [1, 0.5], entry: [0.5, 0], pts: [[850, 115]] });
edge('result', 'SGS', 'SG', { exit: [0.5, 1], entry: [0.75, 0] });
edge('part', 'SG', 'GATE', { exit: [1, 0.1], entry: [0, 0.5] });
edge('part', 'SG', 'ROOT', { exit: [1, 0.6], entry: [0, 0.5] });
edge('instr', 'REC', 'SKJ', { exit: [1, 0.5], entry: [0, 0.5] });
edge('effect', 'SKJ', 'SG', { exit: [1, 0.3], entry: [0.4, 1], pts: [[700, 722], [700, 670], [620, 670]], label: 'status' });
edge('agent', 'LRN', 'SLF', { exit: [0, 0.5], entry: [0.5, 1], pts: [[40, 115], [40, 800], [850, 800]] });
edge('consume', 'SG3', 'SLF', { exit: [0.5, 1], entry: [0.5, 0], label: 'ready' });
edge('result', 'SLF', 'ASM', { exit: [0.5, 1], entry: [0.5, 0] });
edge('effect', 'SLF', 'SG4', { exit: [1, 0.3], entry: [1, 0.5], pts: [[1000, 722], [1000, 576]], label: 'done' });
edge('effect', 'LSY', 'FSG', { exit: [1, 0.5], entry: [0, 0.5] });

raw('LEG0', S.note, 40, 1130, 520, 170, LEGEND('<b>SD rule:</b> a skill opens only when every skill in its gate is done. Nothing saves from a starter tree until the learner taps Save.'));

const p0 = page('SD &#8212; Goal Pursuing', 'opd-sd', 1350, 1340);

/* ═══════════════════════ SD1 — Starter Tree Building ═══════════════════════ */
// The in-zoom of Starter Tree Building: lib/quiet_room/goals/starter_tree.dart (Task 7) and the
// starter tree screen (Task 8). One template process per StarterTemplate, named by tmpl().

raw('F1', S.frame, 330, 40, 1240, 1240, esc('<b>SD1 &#8212; Starter Tree Building</b> &#8212; in-zoomed. Pure: no widget, no Firebase, no clock. Code: <i>starter_tree.dart</i>.'));

node('LRN1', S.ctrl, 60, 90, 230, 50, 'Learner', '');
node('BIG1', S.obj, 60, 520, 230, 90, 'Big Goal', 'due day|practice days a week (1 to 7)');
node('CRS1', S.obj, 380, 80, 300, 70, 'Course', 'word and grammar lesson sheets');
node('REC1', S.obj, 720, 80, 300, 70, 'Study Record', 'whether an item left Learning');

node('TPK', S.human, 1080, 190, 260, 70, 'Template Picking', 'one of four');
node('TPL', S.obj, 1080, 300, 260, 70, 'Starter Template', 'id ' + dot + 'label');
node('SHG', S.det, 380, 190, 640, 70, 'Sheet Gathering', 'sheetsOf, less every sheet whose items have all left Learning');
node('SHT', S.obj, 380, 300, 640, 60, 'Open Lesson Sheets', 'lesson ' + dot + 'kind (words or grammar) ' + dot + 'items');

tmpl('T1', 'talkWithAPerson', 370, 420, 280, 110, 'Talk with a person', 'up to 4 topic skills and a repair skill,|no gate; a story skill gated on them;|an advice skill gated on the story');
tmpl('T2', 'readABook', 670, 420, 280, 110, 'Read a book', 'kana reading, then each sheet in lesson|order, each gated on the one before;|a kanji skill that waits, with no tools');
tmpl('T3', 'passAnExam', 970, 420, 280, 110, 'Pass an exam', 'the sheets of lessons 26 to 50 in order,|each gated on the one before;|a listening skill as a second root');
tmpl('T4', 'everydayTalk', 1270, 420, 280, 110, 'Everyday talk', 'the word sheets of lessons 1 to 25,|each with a spoken can-do,|each gated on the one before');

node('PROP', S.obj, 560, 590, 640, 80, 'Proposed Skills', 'key ' + dot + 'can-do ' + dot + 'tools ' + dot + 'key phrase (kana)|gate: keys of earlier skills ' + dot + 'roots ' + dot + 'waits for');
node('DPL', S.det, 560, 700, 640, 140, 'Day Placing', 'one after another from today; a span of 2 to 6 weeks at the pace;|past the due day: ends on it if 2 weeks remain, else left out with its dependents;|tools all in the goal&#39;s small goals that are active and not done, locked or not: left out;|a later skill gated on it gates on the existing small goal and on the left-out skill&#39;s own gate,|and starts after its end day and after each skill of that gate ends;|the kanji waiting skill is left out when an existing small goal waits on kanji items');
node('TREE', S.obj, 560, 850, 640, 80, 'Starter Tree', 'each skill: start day ' + dot + 'end day = milestone day|gate (keys of earlier skills, ids of existing small goals) ' + dot + 'roots ' + dot + 'success questions');
node('REV', S.human, 560, 980, 300, 80, 'Starter Tree Reviewing', 'remove or edit a skill|nothing saves yet');
node('SAV', S.det, 900, 980, 300, 80, 'Starter Tree Saving', 'on the Save tap, all at once|gate keys become small goal ids');
node('SG1b', S.objTop, 900, 1110, 300, 80, 'Small Goals', 'every kept skill with its gate|a gated skill shows as locked');
node('FS1', S.store, 1290, 1105, 250, 90, 'Firestore', 'users/{uid}/jp_goals');

edge('instr', 'CRS1', 'SHG', { exit: [0.5, 1], entry: [0.2, 0] });
edge('instr', 'REC1', 'SHG', { exit: [0.5, 1], entry: [0.7, 0] });
edge('result', 'SHG', 'SHT', { exit: [0.5, 1], entry: [0.5, 0] });
edge('agent', 'LRN1', 'TPK', { exit: [1, 0.5], entry: [0.5, 0], pts: [[1210, 115]] });
edge('result', 'TPK', 'TPL', { exit: [0.5, 1], entry: [0.5, 0] });
// The other template processes fork off one trunk below Starter Template, above the template row.
edge('instr', 'TPL', 'T1', { exit: [0.3, 1], entry: [0.8, 0], pts: [[1158, 378], [594, 378]] });
edge('instr', 'TPL', 'T2', { exit: [0.3, 1], entry: [0.8, 0], pts: [[1158, 378], [894, 378]] });
edge('instr', 'TPL', 'T3', { exit: [0.3, 1], entry: [0.8, 0], pts: [[1158, 378], [1194, 378]] });
edge('instr', 'TPL', 'T4', { exit: [1, 0.5], entry: [0.5, 0], pts: [[1410, 335]], label: 'picks one' });
edge('consume', 'SHT', 'T1', { exit: [0.1, 1], entry: [0.5, 0] });
edge('consume', 'SHT', 'T2', { exit: [0.5, 1], entry: [0.5, 0] });
edge('consume', 'SHT', 'T3', { exit: [0.95, 1], entry: [0.5, 0], pts: [[1000, 390], [1110, 390]] });
edge('consume', 'SHT', 'T4', { exit: [1, 0.5], entry: [0.2, 0], pts: [[1060, 330], [1060, 400], [1326, 400]] });
edge('result', 'T1', 'PROP', { exit: [0.5, 1], entry: [0, 0.5], pts: [[510, 630]] });
edge('result', 'T2', 'PROP', { exit: [0.5, 1], entry: [0.25, 0] });
edge('result', 'T3', 'PROP', { exit: [0.5, 1], entry: [0.75, 0] });
edge('result', 'T4', 'PROP', { exit: [0.5, 1], entry: [1, 0.5], pts: [[1410, 630]] });
edge('consume', 'PROP', 'DPL', { exit: [0.5, 1], entry: [0.5, 0] });
edge('instr', 'BIG1', 'DPL', { exit: [1, 0.5], entry: [0, 0.5], pts: [[420, 565], [420, 770]], label: 'due day, pace' });
edge('result', 'DPL', 'TREE', { exit: [0.5, 1], entry: [0.5, 0] });
edge('consume', 'TREE', 'REV', { exit: [0.25, 1], entry: [0.5, 0] });
edge('agent', 'LRN1', 'REV', { exit: [0.5, 1], entry: [0, 0.5], pts: [[175, 1020]] });
edge('effect', 'REV', 'TREE', { exit: [0.2, 0], entry: [0.05, 1], label: 'edits' });
// Saving consumes the tree itself, straight down past the right edge of Starter Tree Reviewing.
edge('consume', 'TREE', 'SAV', { exit: [0.765625, 1], entry: [0.5, 0], label: 'on Save' });
edge('result', 'SAV', 'SG1b', { exit: [0.5, 1], entry: [0.5, 0] });
// The save itself writes the goal documents, so the Firestore link starts at the process.
edge('result', 'SAV', 'FS1', { exit: [1, 0.5], entry: [0.5, 0], pts: [[1415, 1020]], label: 'one batch' });

raw('LEG1', S.note, 40, 1300, 560, 170, LEGEND('<b>SD1 rule:</b> a template only proposes. A gate names only earlier skills and existing small goals, every tool is in the course, and every end day falls on or before the big goal&#39;s due day.'));

const p1 = page('SD1 &#8212; Starter Tree Building', 'opd-sd1', 1600, 1500);

/* ═══════════════════════ SD2 — Live Syncing ═══════════════════════ */
// The in-zoom of Live Syncing (Tasks 1 to 3, End state 3): one account open on the phone and
// the web. The course and study record listeners run while the app is open, a goal listener
// while its goal screen is open. None waits for a restart or a resume.

raw('F2', S.frame, 330, 40, 1240, 1000, esc('<b>SD2 &#8212; Live Syncing</b> &#8212; in-zoomed. One account, open on the phone and the web at once.'));

node('PIPE', S.ctrl, 60, 90, 230, 60, 'Course Pipeline', 'pipeline/jp/publish.py');
node('UPL', S.det, 380, 90, 300, 70, 'Course Uploading', 'the files first, the manifest last');
node('CFS', S.store, 740, 70, 300, 100, 'Course Files', 'Storage: users/{uid}/course/|jp_lessons.json ' + dot + 'jp_grammar.json ' + dot + 'img/');
node('MAN', S.store, 1100, 70, 300, 100, 'Course Manifest', 'users/{uid}/jp_course/manifest|a content hash per file');
node('CRL', S.det, 740, 230, 300, 80, 'Course Reloading', 'downloads each file whose hash changed|AccountCourseSource.changes');
node('CCH', S.obj, 740, 360, 300, 70, 'Course Cache', 'a folder on the phone ' + dot + 'memory on the web');
node('CAT', S.obj, 380, 360, 300, 70, 'Lesson Catalog', 'drops its parsed files on each change');

node('GSV', S.det, 380, 500, 300, 70, 'Goal Saving', 'a save replaces the whole document');
node('GDB', S.store, 1100, 490, 300, 90, 'Goal Documents', 'users/{uid}/jp_goals');
node('GLS', S.det, 740, 620, 300, 70, 'Goal Listening', 'GoalStore.changes, a snapshot listener');
node('GSN', S.obj, 380, 620, 300, 70, 'Goal Snapshot', 'every big and small goal now|the goal screens redraw');

node('ANS', S.obj, 60, 760, 230, 70, 'Answer', 'given on this device');
node('ARC', S.det, 60, 880, 230, 70, 'Answer Recording', 'JpStore.recordAnswer');
node('LST', S.obj, 380, 760, 300, 80, 'Local Study Store', 'JpStore ' + dot + 'sync cursor|localWrites');
node('APS', S.det, 740, 760, 300, 80, 'Answer Pushing', 'each event with serverAt|after a short wait, one sync');
node('EVT', S.store, 1100, 750, 300, 100, 'Study Events', 'users/{uid}/jp_events ' + dot + 'jp_days');
node('APL', S.det, 740, 900, 300, 80, 'Answer Pulling', 'JpRemote.changes: newer than the cursor,|this device&#39;s own pushes left out');

edge('agent', 'PIPE', 'UPL', { exit: [1, 0.5], entry: [0, 0.5] });
edge('result', 'UPL', 'CFS', { exit: [1, 0.5], entry: [0, 0.5] });
edge('result', 'UPL', 'MAN', { exit: [0.5, 0], entry: [0.5, 0], pts: [[530, 55], [1250, 55]], label: 'last' });
edge('listen', 'MAN', 'CRL', { exit: [0.5, 1], entry: [1, 0.5], pts: [[1250, 270]], label: 'manifest changed' });
edge('instr', 'CFS', 'CRL', { exit: [0.5, 1], entry: [0.5, 0] });
edge('result', 'CRL', 'CCH', { exit: [0.5, 1], entry: [0.5, 0] });
// Course Reloading makes Lesson Catalog drop its parsed files. No link joins the two objects.
edge('effect', 'CRL', 'CAT', { exit: [0, 0.5], entry: [0.5, 0], pts: [[530, 270]] });

edge('result', 'GSV', 'GDB', { exit: [1, 0.5], entry: [0, 0.5], label: 'phone or web' });
edge('listen', 'GDB', 'GLS', { exit: [0.5, 1], entry: [1, 0.5], pts: [[1250, 655]], label: 'a goal changed' });
edge('result', 'GLS', 'GSN', { exit: [0, 0.5], entry: [1, 0.5] });

edge('consume', 'ANS', 'ARC', { exit: [0.5, 1], entry: [0.5, 0] });
edge('result', 'ARC', 'LST', { exit: [1, 0.5], entry: [0.25, 1], pts: [[455, 915]] });
edge('listen', 'LST', 'APS', { exit: [1, 0.5], entry: [0, 0.5], label: 'local write' });
edge('result', 'APS', 'EVT', { exit: [1, 0.5], entry: [0, 0.5] });
edge('listen', 'EVT', 'APL', { exit: [0.5, 1], entry: [1, 0.5], pts: [[1250, 940]], label: 'other device' });
edge('result', 'APL', 'LST', { exit: [0, 0.5], entry: [0.5, 1], pts: [[530, 940]] });

raw('LEG2', S.note, 40, 1060, 560, 190, LEGEND('<b>SD2 rule:</b> the study record listeners (Answer Pushing, Answer Pulling) stop before a sign-out, an account delete or an account switch wipes local data. The course watch stops on a sign-out or an account switch. A goal listener ends with its goal screen. Offline, a listener brings nothing new and the cached copy stays.'));

const p2 = page('SD2 &#8212; Live Syncing', 'opd-sd2', 1600, 1260);

fs.writeFileSync(OUT, `<mxfile host="app.diagrams.net">\n${p0}\n${p1}\n${p2}\n</mxfile>\n`);
console.log('wrote', OUT, fs.statSync(OUT).size, 'bytes');
