// Tests for the sheet extraction (plan 2026-12-16-sheet-upload-and-extraction,
// Task 2, End state 2).
// Run: node --test firebase/sheet_functions/*.test.js
//
// No network and no npm package (PIN-16): Firestore, Storage, the model and
// the PDF reader are fakes, and the prompt is a fake prompt, because
// prompt.md belongs to Task 16. The model's reply is the committed
// fixtures/reply-te-form.json. The count-only call (plan
// 2026-12-19-navigation-and-journeys, Task 20) gets a fake count prompt and
// COUNT_REPLY, the counts of that fixture.
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const config = require('./config.js');
const lean = require('./lean.js');
const {
  COUNT_MAX_TOKENS,
  COUNT_PROMPT_FILE,
  ExtractError,
  IMAGE_TYPES,
  PROMPT_FILE,
  extractSheet,
  monthKey,
  openRouterModel,
  parseReply,
  readPages,
  readPromptFile,
  RUN_BUDGET_MS,
  systemMessage,
} = require('./extract.js');

const UID = 'u1';
const SHEET = 'sheet-1';
const MATERIAL = `users/${UID}/jp_materials/${SHEET}`;
const FOLDER = `users/${UID}/sheets/${SHEET}/`;
const RESULT = `${FOLDER}lean.json`;
const NOW = new Date('2026-12-19T10:00:00Z');
const USAGE = `users/${UID}/jp_usage/2026-12`;
const FAKE_PROMPT = 'FAKE PROMPT: write the lean records for this sheet.';
const REPLY = fs.readFileSync(path.join(__dirname, 'fixtures', 'reply-te-form.json'), 'utf8');
const FAKE_COUNT_PROMPT = 'FAKE COUNT PROMPT: count what this sheet prints.';
// What the fixture reply's one sheet record holds, so the default count finds no gap.
const COUNT_REPLY = JSON.stringify({ sheets: [{ items: 5, examples: 2, tableRows: 4 }] });

// ---- fakes ---------------------------------------------------------------

function fakeDb(initial = {}) {
  const docs = new Map(Object.entries(initial).map(([k, v]) => [k, structuredClone(v)]));
  const snap = (p) => {
    const d = docs.get(p);
    return { exists: d !== undefined, data: () => (d === undefined ? undefined : structuredClone(d)) };
  };
  const apply = (p, data, merge) => {
    if (!merge && !docs.has(p)) throw new Error(`NOT_FOUND: ${p}`);
    docs.set(p, { ...(docs.get(p) || {}), ...structuredClone(data) });
  };
  return {
    docs,
    transactions: 0,
    doc(p) {
      return {
        path: p,
        get: async () => snap(p),
        update: async (data) => apply(p, data, false),
      };
    },
    async runTransaction(fn) {
      this.transactions += 1;
      const staged = [];
      const tx = {
        get: async (ref) => snap(ref.path),
        set: (ref, data, opts) => staged.push(() => (opts && opts.merge
          ? apply(ref.path, data, true)
          : docs.set(ref.path, structuredClone(data)))),
        update: (ref, data) => staged.push(() => apply(ref.path, data, false)),
      };
      const out = await fn(tx);
      staged.forEach((f) => f());
      return out;
    },
  };
}

function fakeBucket(files = {}) {
  const store = new Map(Object.entries(files));
  const downloads = [];
  const deletes = [];
  return {
    store,
    downloads,
    deletes,
    async getFiles({ prefix }) {
      const names = [...store.keys()].filter((n) => n.startsWith(prefix));
      // Storage gives the size as a decimal string; a fake file may claim a size.
      return [names.map((name) => ({
        name,
        metadata: {
          contentType: store.get(name).contentType,
          size: String(store.get(name).size ?? store.get(name).bytes.length),
        },
        async download() {
          downloads.push(name);
          return [store.get(name).bytes];
        },
      }))];
    },
    file(name) {
      return {
        async save(data, opts) {
          store.set(name, { bytes: Buffer.from(data), contentType: opts.contentType });
        },
        async delete(opts = {}) {
          deletes.push(name);
          if (!store.has(name) && !opts.ignoreNotFound) throw new Error(`NOT_FOUND: ${name}`);
          store.delete(name);
        },
      };
    },
  };
}

// A fake PDF: its bytes name its page count, "%PDF pages=6".
function fakePdfBytes(pages, tag = '') {
  return Buffer.from(`%PDF pages=${pages}${tag}`);
}

const fakePdf = {
  cuts: [],
  async pageCount(bytes) {
    return Number(/pages=(\d+)/.exec(Buffer.from(bytes).toString())[1]);
  },
  async firstPages(bytes, n) {
    this.cuts.push(n);
    return fakePdfBytes(n, ' cut');
  },
};

// The count-only call answers FAKE_COUNT_PROMPT with [countReply], or never answers when it
// is 'hang'. Every other call is the extraction, answered with [reply].
function fakeModel(reply = REPLY, countReply = COUNT_REPLY) {
  return {
    calls: [],
    async complete(args) {
      this.calls.push(args);
      const answer = args.system === FAKE_COUNT_PROMPT ? countReply : reply;
      if (answer === 'hang') return new Promise(() => {});
      if (answer instanceof Error) throw answer;
      return { text: answer };
    },
  };
}

function extractionCalls(model) {
  return model.calls.filter((c) => c.system !== FAKE_COUNT_PROMPT);
}

function countCalls(model) {
  return model.calls.filter((c) => c.system === FAKE_COUNT_PROMPT);
}

function pdfFile(pages) {
  return { bytes: fakePdfBytes(pages), contentType: 'application/pdf' };
}

// The first bytes of each picture type the model reads. A fake picture starts with them,
// because the function reads a picture's type from its bytes.
const HEADS = {
  'image/jpeg': '\xff\xd8\xff',
  'image/png': '\x89PNG\r\n\x1a\n',
  'image/webp': 'RIFF0000WEBP',
  'image/gif': 'GIF89a',
};

function pictureBytes(contentType, tag) {
  return Buffer.from(`${HEADS[contentType]}${tag}`, 'latin1');
}

function jpgFile(tag) {
  return { bytes: pictureBytes('image/jpeg', `JPG ${tag}`), contentType: 'image/jpeg' };
}

function setup({
  material = { kind: 'sheet', status: 'extracting' }, files, usage, reply, prompt,
  countReply, countPrompt, config: cfg,
} = {}) {
  const initial = {};
  if (material) initial[MATERIAL] = material;
  if (usage !== undefined) initial[USAGE] = usage;
  const db = fakeDb(initial);
  const bucket = fakeBucket(files || {
    [`${FOLDER}page-1.jpg`]: jpgFile('one'),
    [`${FOLDER}page-2.pdf`]: pdfFile(2),
  });
  const model = fakeModel(reply, countReply);
  fakePdf.cuts = [];
  const deps = {
    db, bucket, model, pdf: fakePdf, now: () => NOW,
    prompt: prompt === undefined ? FAKE_PROMPT : prompt,
    countPrompt: countPrompt === undefined ? FAKE_COUNT_PROMPT : countPrompt,
    ...(cfg ? { config: cfg } : {}),
  };
  return { db, bucket, model, deps, run: () => extractSheet({ uid: UID, sheetId: SHEET }, deps) };
}

function pagesSent(call) {
  return call.content.filter((p) => p.type !== 'text');
}

function decoded(part) {
  const url = part.type === 'file' ? part.file.file_data : part.image_url.url;
  return Buffer.from(url.split(',')[1], 'base64').toString('latin1').replace(HEADS['image/jpeg'], '');
}

// ---- the extraction ------------------------------------------------------

test('the fixture pages give valid lean records at lean.json, and the sheet moves to review', async () => {
  const { db, bucket, model, run } = setup();
  const result = await run();

  assert.equal(result.status, 'review');
  // The extraction, then the count-only call.
  assert.equal(model.calls.length, 2);
  assert.equal(extractionCalls(model).length, 1);
  assert.equal(model.calls[1].system, FAKE_COUNT_PROMPT);
  const call = model.calls[0];
  assert.equal(call.model, config.EXTRACTOR_MODEL);
  assert.equal(call.maxTokens, config.MAX_OUTPUT_TOKENS);
  // The prompt, then the lean contract as lean.py writes it.
  assert.ok(call.system.startsWith(FAKE_PROMPT));
  assert.ok(call.system.includes(lean.CONTRACT));
  // The model reads the pages themselves: a picture and a PDF, in name order.
  const sent = pagesSent(call);
  assert.deepEqual(sent.map((p) => p.type), ['image_url', 'file']);
  assert.ok(sent[0].image_url.url.startsWith('data:image/jpeg;base64,'));
  assert.equal(decoded(sent[0]), 'JPG one');
  assert.equal(sent[1].file.filename, 'page-2.pdf');
  assert.equal(decoded(sent[1]), '%PDF pages=2');

  const saved = JSON.parse(bucket.store.get(RESULT).bytes.toString());
  assert.equal(bucket.store.get(RESULT).contentType, 'application/json');
  assert.deepEqual(lean.errors(saved), []);
  const expected = JSON.parse(REPLY);
  expected.sheets[0].id = SHEET;
  expected.pages = [
    { page: 1, file: 'page-1.jpg', place: 1 },
    { page: 2, file: 'page-2.pdf', place: 1 },
    { page: 3, file: 'page-2.pdf', place: 2 },
  ];
  assert.deepEqual(saved, expected);

  const material = db.docs.get(MATERIAL);
  assert.equal(material.status, 'review');
  assert.equal(material.failure, undefined);
  assert.equal(material.cutPages, undefined);
  assert.deepEqual(material.extractedAt, NOW);
  // The counts match the records, so no warning rides on the material.
  assert.equal(material.warnings, undefined);
  assert.deepEqual(result.warnings, []);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1, countChecks: 1 });
});

// ---- the count-only call ---------------------------------------------------

test('the count-only call reads the same pages with the same model', async () => {
  const { model, run } = setup();
  assert.equal((await run()).status, 'review');
  const [extraction] = extractionCalls(model);
  const [count] = countCalls(model);
  assert.equal(count.model, config.EXTRACTOR_MODEL);
  assert.equal(count.model, extraction.model);
  assert.deepEqual(pagesSent(count), pagesSent(extraction));
  assert.equal(count.maxTokens, COUNT_MAX_TOKENS);
  // It asks for counts only: the extraction prompt and the contract stay out.
  assert.equal(count.system, FAKE_COUNT_PROMPT);
  assert.ok(!count.system.includes(lean.CONTRACT));
});

test('a sheet that prints more than its records hold warns with count gap', async () => {
  // #567: jlpt-02-counters.pdf lost 3 of its 6 example sentences and items, silently.
  const countReply = JSON.stringify({ sheets: [{ items: 9, examples: 6, tableRows: 4 }] });
  const { db, bucket, run } = setup({ countReply });
  const result = await run();
  assert.equal(result.status, 'review');
  const expected = [
    `count gap: sheet ${SHEET} items: the sheet prints 9, the record holds 5`,
    `count gap: sheet ${SHEET} examples: the sheet prints 6, the record holds 2`,
  ];
  assert.deepEqual(result.warnings, expected);
  assert.deepEqual(db.docs.get(MATERIAL).warnings, expected);
  assert.ok(expected.every((w) => w.startsWith(lean.COUNT_GAP)));
  // A gap never refuses the records.
  assert.equal(bucket.store.has(RESULT), true);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1, countChecks: 1 });
});

test('the count call adds to countChecks beside the month\'s other counts', async () => {
  const { db, run } = setup({ usage: { extractions: 2, countChecks: 7, voices: 1 } });
  assert.equal((await run()).status, 'review');
  assert.deepEqual(db.docs.get(USAGE), { extractions: 3, countChecks: 8, voices: 1 });
});

test('a count call that fails or sends no counts drops only the count gaps', async () => {
  for (const countReply of [
    new Error('socket hang up'),
    'Here are the counts: 9 items.',
    '{"items": 9}',
    '{"sheets": {"items": 9}}',
    '{"sheets": [{"items": "9"}]}',
  ]) {
    const { db, bucket, run } = setup({ countReply });
    const result = await run();
    assert.equal(result.status, 'review', String(countReply));
    assert.deepEqual(result.warnings, [], String(countReply));
    assert.equal(bucket.store.has(RESULT), true);
    assert.equal(db.docs.get(MATERIAL).status, 'review');
    // The call was made, so it counts.
    assert.deepEqual(db.docs.get(USAGE), { extractions: 1, countChecks: 1 });
  }
});

test('a count call that runs past the budget is dropped and the sheet still reaches review', async () => {
  const { db, run } = setup({ countReply: 'hang', config: { RUN_BUDGET_MS: 20 } });
  const result = await run();
  assert.equal(result.status, 'review');
  assert.deepEqual(result.warnings, []);
  assert.equal(db.docs.get(MATERIAL).status, 'review');
});

test('with no time left in the budget the count call is never made nor counted', async () => {
  const { db, model, run } = setup({ config: { RUN_BUDGET_MS: 0 } });
  assert.equal((await run()).status, 'review');
  assert.equal(countCalls(model).length, 0);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1 });
});

test('with no count prompt the count call is skipped and nothing more is counted', async () => {
  const { db, model, run } = setup({ countPrompt: '' });
  assert.equal((await run()).status, 'review');
  assert.equal(model.calls.length, 1);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1 });
});

test('refused records make no count call', async () => {
  const { db, model, run } = setup({ reply: '{"sheets": []}' });
  assert.equal((await run()).failure, 'empty');
  assert.equal(countCalls(model).length, 0);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1 });
});

test('the count prompt sits beside prompt.md and asks for the three counts', () => {
  assert.equal(path.dirname(COUNT_PROMPT_FILE), path.dirname(PROMPT_FILE));
  const text = readPromptFile(COUNT_PROMPT_FILE);
  assert.ok(text, 'count_prompt.md is missing or empty');
  for (const field of ['items', 'examples', 'tableRows']) assert.ok(text.includes(`"${field}"`), field);
});

test('the count prompt counts a sentence whose blank sits beside it, as prompt.md records it', () => {
  const flat = (file) => readPromptFile(file).replace(/\s+/g, ' ');
  const rule = 'A whole sentence whose blank sits beside it, asking only for its reading or its translation,';
  assert.ok(flat(PROMPT_FILE).includes(`${rule} is an example`), 'prompt.md lost the rule');
  assert.ok(flat(COUNT_PROMPT_FILE).includes(`${rule} counts.`), 'count_prompt.md lacks the rule');
});

test('the extractSheet doc names every deps field the function reads', () => {
  const source = fs.readFileSync(path.join(__dirname, 'extract.js'), 'utf8');
  const line = source.match(/^ \* deps: \{([^}]*)\}$/m);
  assert.ok(line, 'the deps signature line is missing');
  const named = new Set(line[1].split(',').map((s) => s.trim().replace(/\?$/, '')));
  const read = new Set([...extractSheet.toString().matchAll(/\bdeps\.(\w+)/g)].map((m) => m[1]));
  const destructured = extractSheet.toString().match(/const \{([^}]*)\} = deps;/);
  for (const name of destructured ? destructured[1].split(',') : []) read.add(name.trim());
  assert.ok(read.size > 0);
  for (const name of read) assert.ok(named.has(name), `deps.${name} is not in the doc's deps line`);
  for (const name of named) {
    if (name === 'config') continue;
    assert.ok(source.includes(` * - ${name}:`) || source.includes(`${name}()`), `${name} has no doc bullet`);
  }
  assert.match(source, / \* - config:.*RUN_BUDGET_MS/);
});

test('a sheet record takes its id from the material, never from the model', async () => {
  const two = JSON.parse(REPLY);
  two.sheets.push({ ...two.sheets[0], id: 'whatever' });
  const { bucket, run } = setup({ reply: JSON.stringify(two) });
  assert.equal((await run()).status, 'review');
  const saved = JSON.parse(bucket.store.get(RESULT).bytes.toString());
  assert.deepEqual(saved.sheets.map((s) => s.id), [`${SHEET}-1`, `${SHEET}-2`]);
});

test('a reply in a json code fence is read', async () => {
  const { run } = setup({ reply: `\`\`\`json\n${REPLY}\n\`\`\`` });
  assert.equal((await run()).status, 'review');
});

test('a material the app adds with no status starts as extracting', async () => {
  const { db, run } = setup({ material: { kind: 'sheet', addedAt: 1 } });
  assert.equal((await run()).status, 'review');
  assert.equal(db.docs.get(MATERIAL).status, 'review');
});

test('the warnings of valid records ride on the material', async () => {
  const warned = {
    sheets: [{
      id: 'x', title: 'Asking',
      examples: [
        { text: '水{みず}を ください。', en: 'Water, please.' },
        { text: 'お茶{ちゃ}を ください。', en: 'Tea, please.' },
      ],
      patterns: [{ pattern: '〜を ください', explain: 'asking', key: 'ください' }],
    }],
  };
  const countReply = JSON.stringify({ sheets: [{ items: 0, examples: 2, tableRows: 0 }] });
  const { db, run } = setup({ reply: JSON.stringify(warned), countReply });
  const result = await run();
  assert.equal(result.status, 'review');
  assert.equal(db.docs.get(MATERIAL).warnings.length, 1);
  assert.match(db.docs.get(MATERIAL).warnings[0], /fixed tail/);
});

// ---- malformed output ----------------------------------------------------

test('a reply that is not JSON is refused: the sheet fails and nothing is written', async () => {
  const { db, bucket, run } = setup({ reply: 'Here are the words: 水, 飲む.' });
  const result = await run();
  assert.deepEqual(result, { status: 'failed', failure: 'malformed' });
  assert.equal(bucket.store.has(RESULT), false);
  assert.equal(db.docs.get(MATERIAL).status, 'failed');
  assert.equal(db.docs.get(MATERIAL).failure, 'malformed');
  // The extraction started, so it counts.
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1 });
});

test('records that fail lean.errors() are refused, with the errors on the material', async () => {
  const bad = JSON.parse(REPLY);
  bad.sheets[0].items[0].kana = 'iku';
  bad.sheets[0].tables[0].marked.push([0, 0]);
  const { db, bucket, run } = setup({ reply: JSON.stringify(bad) });
  const result = await run();
  assert.deepEqual(result, { status: 'failed', failure: 'invalid' });
  assert.equal(bucket.store.has(RESULT), false);
  const material = db.docs.get(MATERIAL);
  assert.equal(material.status, 'failed');
  assert.match(material.failureDetail, /item 0: 'kana' is not kana: 'iku'/);
  assert.match(material.failureDetail, /mark \[0, 0\] is on a label/);
});

test('a reply with no sheets list, or nothing to learn, is refused', async () => {
  for (const [reply, failure] of [
    ['{"words": ["水"]}', 'invalid'],
    ['[]', 'invalid'],
    ['{"sheets": []}', 'empty'],
    ['{"sheets": [{"id": "x", "title": "blank", "items": []}]}', 'empty'],
    ['{"sheets": [{"notes": ["A tip."]}], "unread": []}', 'empty'],
    // Records or an unread list of the wrong shape are invalid, never empty.
    ['{"sheets": [null]}', 'invalid'],
    ['{"sheets": [{"items": "none"}]}', 'invalid'],
    ['{"sheets": [{"items": {}}]}', 'invalid'],
    ['{"sheets": [], "unread": {}}', 'invalid'],
    ['{"sheets": [], "unread": [{"page": 1}]}', 'invalid'],
  ]) {
    const { db, bucket, run } = setup({ reply });
    assert.deepEqual(await run(), { status: 'failed', failure }, reply);
    assert.equal(bucket.store.has(RESULT), false);
    assert.equal(db.docs.get(MATERIAL).status, 'failed');
  }
});

test('a reply with no records that lists an unread page is not empty', async () => {
  const reply = '{"sheets": [], "unread": [{"page": 1, "reason": "blurry"}]}';
  const { bucket, run } = setup({ reply });
  assert.equal((await run()).status, 'review');
  assert.equal(bucket.store.has(RESULT), true);
});

test('a model call that throws fails the sheet with model', async () => {
  const { db, bucket, run } = setup({ reply: new Error('socket hang up') });
  assert.deepEqual(await run(), { status: 'failed', failure: 'model' });
  assert.equal(db.docs.get(MATERIAL).failure, 'model');
  // The detail never carries the thrown message, which could hold a key.
  assert.equal(db.docs.get(MATERIAL).failureDetail, 'the extraction stopped');
  // The material still exists, so no result is deleted.
  assert.deepEqual(bucket.deletes, []);
});

// ---- a material deleted during the run -----------------------------------------

test('a material deleted during the model call leaves no lean.json behind', async () => {
  const { db, bucket, model, run } = setup();
  const complete = model.complete.bind(model);
  model.complete = async (args) => {
    db.docs.delete(MATERIAL);
    return complete(args);
  };
  assert.deepEqual(await run(), { status: 'failed', failure: 'model' });
  assert.equal(bucket.store.has(RESULT), false);
  assert.deepEqual(bucket.deletes, [RESULT]);
  assert.equal(db.docs.has(MATERIAL), false);
  // countPrinted re-reads the material and skips both the count call and its usage write.
  assert.equal(countCalls(model).length, 0);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1 });
});

test('a material deleted before any result is written fails quietly', async () => {
  const { db, bucket, model, run } = setup({ reply: new Error('socket hang up') });
  const complete = model.complete.bind(model);
  model.complete = async (args) => {
    db.docs.delete(MATERIAL);
    return complete(args);
  };
  assert.deepEqual(await run(), { status: 'failed', failure: 'model' });
  assert.equal(bucket.store.has(RESULT), false);
  assert.equal(db.docs.has(MATERIAL), false);
});

test('parseReply refuses text that is not JSON with ExtractError malformed', () => {
  assert.throws(() => parseReply('nope'), (e) => e instanceof ExtractError && e.failure === 'malformed');
  assert.throws(() => parseReply(undefined), (e) => e instanceof ExtractError && e.failure === 'malformed');
  assert.deepEqual(parseReply('```\n{"sheets": []}\n```'), { sheets: [] });
});

// ---- the page cap ----------------------------------------------------------

test('no page past the page cap is read, and the material records cutPages', async () => {
  assert.equal(config.PAGE_CAP, 4);
  const files = {
    [`${FOLDER}a.pdf`]: pdfFile(3),
    [`${FOLDER}b.jpg`]: jpgFile('b'),
    [`${FOLDER}c.jpg`]: jpgFile('c'),
    [`${FOLDER}d.pdf`]: pdfFile(2),
  };
  const { db, bucket, model, run } = setup({ files });
  const result = await run();

  assert.equal(result.status, 'review');
  assert.deepEqual(result.cutPages, { read: 4 });
  const sent = pagesSent(model.calls[0]);
  assert.deepEqual(sent.map(decoded), ['%PDF pages=3', 'JPG b']);
  // The files that start past the cap are never downloaded.
  assert.deepEqual(bucket.downloads, [`${FOLDER}a.pdf`, `${FOLDER}b.jpg`]);
  assert.deepEqual(db.docs.get(MATERIAL).cutPages, { read: 4 });
});

test('a PDF that crosses the page cap is cut to the pages before it', async () => {
  const { db, model, run } = setup({ files: { [`${FOLDER}sheet.pdf`]: pdfFile(9) } });
  const result = await run();
  assert.equal(result.status, 'review');
  assert.deepEqual(fakePdf.cuts, [config.PAGE_CAP]);
  const sent = pagesSent(model.calls[0]);
  assert.equal(sent.length, 1);
  assert.equal(decoded(sent[0]), `%PDF pages=${config.PAGE_CAP} cut`);
  assert.deepEqual(db.docs.get(MATERIAL).cutPages, { read: config.PAGE_CAP });
});

test('pages in name order: page-2 before page-10, and exactly the cap is no cut', async () => {
  const files = {};
  for (const n of [10, 2, 1, 3]) files[`${FOLDER}page-${n}.jpg`] = jpgFile(String(n));
  const { db, model, run } = setup({ files });
  const result = await run();
  assert.equal(result.cutPages, undefined);
  assert.deepEqual(pagesSent(model.calls[0]).map(decoded), ['JPG 1', 'JPG 2', 'JPG 3', 'JPG 10']);
  assert.equal(db.docs.get(MATERIAL).cutPages, undefined);
});

test('the page cap comes from config.js', async () => {
  const { model, deps } = setup({
    files: { [`${FOLDER}a.jpg`]: jpgFile('a'), [`${FOLDER}b.jpg`]: jpgFile('b') },
  });
  deps.config = { PAGE_CAP: 1 };
  const result = await extractSheet({ uid: UID, sheetId: SHEET }, deps);
  assert.deepEqual(result.cutPages, { read: 1 });
  assert.deepEqual(pagesSent(model.calls[0]).map(decoded), ['JPG a']);
});

test('results and subfolders are not pages, and an upload with no page fails without counting', async () => {
  const files = {
    [`${FOLDER}lean.json`]: { bytes: Buffer.from('{}'), contentType: 'application/json' },
    [`${FOLDER}voices/line-1.mp3`]: { bytes: Buffer.from('mp3'), contentType: 'audio/mpeg' },
    [`${FOLDER}notes.txt`]: { bytes: Buffer.from('txt'), contentType: 'text/plain' },
    [`users/${UID}/sheets/${SHEET}-other/page-1.jpg`]: jpgFile('other'),
  };
  const { db, model, run } = setup({ files });
  assert.deepEqual(await run(), { status: 'failed', failure: 'no-pages' });
  assert.equal(model.calls.length, 0);
  assert.equal(db.docs.has(USAGE), false);
});

// ---- the page types the model reads ----------------------------------------

test('a declared image type outside IMAGE_TYPES is not a page, so the upload fails before the count', async () => {
  for (const [name, contentType] of [
    ['page-1.heic', 'image/heic'],
    ['page-1.svg', 'image/svg+xml'],
    ['page-1', 'image/tiff'],
  ]) {
    const files = { [`${FOLDER}${name}`]: { bytes: Buffer.from('IMG'), contentType } };
    const { db, bucket, model, run } = setup({ files });
    assert.deepEqual(await run(), { status: 'failed', failure: 'no-pages' }, contentType);
    assert.equal(model.calls.length, 0);
    assert.equal(bucket.downloads.length, 0);
    assert.equal(db.docs.has(USAGE), false);
  }
});

test('each image type the model reads passes with no file extension', async () => {
  // The model reads these four types: a literal list, not read from extract.js.
  const readable = ['image/jpeg', 'image/png', 'image/webp', 'image/gif'];
  assert.deepEqual([...new Set(Object.values(IMAGE_TYPES))].sort(), [...readable].sort());
  for (const contentType of readable) {
    const files = { [`${FOLDER}page-1`]: { bytes: pictureBytes(contentType, 'IMG'), contentType } };
    const { model, run } = setup({ files });
    assert.equal((await run()).status, 'review', contentType);
    assert.ok(pagesSent(model.calls[0])[0].image_url.url.startsWith(`data:${contentType};base64,`));
  }
});

test('a known extension still makes a file a page when the declared type is outside IMAGE_TYPES', async () => {
  const files = { [`${FOLDER}page-1.png`]: { bytes: pictureBytes('image/png', 'IMG'), contentType: 'application/octet-stream' } };
  const { model, run } = setup({ files });
  assert.equal((await run()).status, 'review');
  assert.ok(pagesSent(model.calls[0])[0].image_url.url.startsWith('data:image/png;base64,'));
});

test('a picture goes to the model with the type its bytes hold, not the declared one', async () => {
  const files = { [`${FOLDER}page-1.jpg`]: { bytes: pictureBytes('image/png', 'IMG'), contentType: 'image/jpeg' } };
  const { model, run } = setup({ files });
  assert.equal((await run()).status, 'review');
  assert.ok(pagesSent(model.calls[0])[0].image_url.url.startsWith('data:image/png;base64,'));
});

// ---- the page size cap -------------------------------------------------------

test('the page size cap is 20 MiB', () => {
  assert.equal(config.MAX_PAGE_BYTES, 20971520);
});

// An estimate, not a measured run: each read page is kept as base64 (4/3 of
// its bytes), JSON.stringify copies that into a two-byte string, and fetch
// encodes the body to UTF-8 once more. The baseline covers Node and
// firebase-admin.
test('the extraction function memory holds PAGE_CAP pages at the size cap', () => {
  const src = fs.readFileSync(path.join(__dirname, 'index.js'), 'utf8');
  const settings = [...src.matchAll(/memory:\s*'(\d+)(MiB|GiB)'/g)];
  assert.equal(settings.length, 1, 'index.js sets one memory value');
  const [, amount, unit] = settings[0];
  const mib = Number(amount) * (unit === 'GiB' ? 1024 : 1);
  const rawMiB = (config.PAGE_CAP * config.MAX_PAGE_BYTES) / (1024 * 1024);
  const base64MiB = (rawMiB * 4) / 3;
  const peakMiB = base64MiB + 2 * base64MiB + base64MiB;
  const baselineMiB = 256;
  assert.ok(
    mib >= peakMiB + baselineMiB,
    `memory ${mib}MiB is below the estimated peak ${Math.ceil(peakMiB + baselineMiB)}MiB`,
  );
});

// A count call past the function timeout would strand the sheet in
// `extracting`, so the run budget must end before index.js timeoutSeconds.
test('RUN_BUDGET_MS ends inside the extraction function timeout', () => {
  const src = fs.readFileSync(path.join(__dirname, 'index.js'), 'utf8');
  const settings = [...src.matchAll(/timeoutSeconds:\s*(\d+)/g)];
  assert.equal(settings.length, 1, 'index.js sets one timeoutSeconds value');
  const timeoutMs = Number(settings[0][1]) * 1000;
  assert.ok(
    RUN_BUDGET_MS < timeoutMs,
    `RUN_BUDGET_MS ${RUN_BUDGET_MS} is not below the ${timeoutMs} ms function timeout`,
  );
});

// What the saved result says of the pages the function did not read.
function savedUnread(bucket) {
  return JSON.parse(bucket.store.get(RESULT).bytes.toString()).unread;
}

test('a page file over the size cap is never downloaded, and the other page is read', async () => {
  const files = {
    [`${FOLDER}page-1.jpg`]: jpgFile('one'),
    [`${FOLDER}page-2.pdf`]: { ...pdfFile(2), size: config.MAX_PAGE_BYTES + 1 },
  };
  const { db, bucket, model, run } = setup({ files });
  assert.equal((await run()).status, 'review');
  assert.deepEqual(bucket.downloads, [`${FOLDER}page-1.jpg`]);
  assert.deepEqual(pagesSent(model.calls[0]).map(decoded), ['JPG one']);
  assert.deepEqual(savedUnread(bucket), [{ page: 2, reason: 'too-large', source: 'pdf' }]);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1, countChecks: 1 });
});

test('a page file of exactly the size cap is read', async () => {
  const files = { [`${FOLDER}page-1.jpg`]: { ...jpgFile('one'), size: config.MAX_PAGE_BYTES } };
  const { run } = setup({ files });
  assert.equal((await run()).status, 'review');
});

test('the size cap comes from config.js', async () => {
  const { bucket, model, deps } = setup({ files: { [`${FOLDER}page-1.jpg`]: jpgFile('one') } });
  deps.config = { MAX_PAGE_BYTES: 3 };
  assert.equal((await extractSheet({ uid: UID, sheetId: SHEET }, deps)).status, 'review');
  assert.equal(model.calls.length, 0);
  assert.deepEqual(savedUnread(bucket), [{ page: 1, reason: 'too-large', source: 'picture' }]);
});

test('readPages lists a file over maxBytes before it downloads it', async () => {
  const bucket = fakeBucket({
    [`${FOLDER}a.jpg`]: jpgFile('a'),
    [`${FOLDER}b.jpg`]: { ...jpgFile('b'), size: 11 },
  });
  const [files] = await bucket.getFiles({ prefix: FOLDER });
  const small = await readPages(files, { pdf: fakePdf, cap: 4, maxBytes: 10 });
  assert.deepEqual(small.unread, [{ page: 2, reason: 'too-large', source: 'picture' }]);
  assert.deepEqual(small.parts.map((p) => p.pages), [[1]]);
  assert.deepEqual(bucket.downloads, [`${FOLDER}a.jpg`]);
  const read = await readPages(files, { pdf: fakePdf, cap: 4, maxBytes: 11 });
  assert.deepEqual(read.parts.map((p) => p.pages), [[1], [2]]);
  assert.deepEqual(read.unread, []);
});

test('an oversized file past the page cap is never downloaded, and the sheet still reaches review', async () => {
  const files = {};
  for (const n of [1, 2, 3, 4]) files[`${FOLDER}page-${n}.jpg`] = jpgFile(String(n));
  files[`${FOLDER}page-5.jpg`] = { ...jpgFile('5'), size: config.MAX_PAGE_BYTES + 1 };
  const { db, bucket, model, run } = setup({ files });
  const result = await run();
  assert.equal(result.status, 'review');
  assert.deepEqual(result.cutPages, { read: 4 });
  assert.deepEqual(bucket.downloads, [1, 2, 3, 4].map((n) => `${FOLDER}page-${n}.jpg`));
  assert.deepEqual(pagesSent(model.calls[0]).map(decoded), ['JPG 1', 'JPG 2', 'JPG 3', 'JPG 4']);
  assert.deepEqual(db.docs.get(MATERIAL).cutPages, { read: 4 });
});

test('an oversized file at the last place under the page cap is listed, never downloaded', async () => {
  const files = {};
  for (const n of [1, 2, 3]) files[`${FOLDER}page-${n}.jpg`] = jpgFile(String(n));
  files[`${FOLDER}page-4.jpg`] = { ...jpgFile('4'), size: config.MAX_PAGE_BYTES + 1 };
  files[`${FOLDER}page-5.jpg`] = jpgFile('5');
  const { bucket, model, run } = setup({ files });
  const result = await run();
  assert.equal(result.status, 'review');
  // The file it could not open still takes its page number, so page 5 is past the cap.
  assert.deepEqual(result.cutPages, { read: 4 });
  assert.deepEqual(bucket.downloads, [1, 2, 3].map((n) => `${FOLDER}page-${n}.jpg`));
  assert.deepEqual(pagesSent(model.calls[0]).map(decoded), ['JPG 1', 'JPG 2', 'JPG 3']);
  assert.deepEqual(savedUnread(bucket), [{ page: 4, reason: 'too-large', source: 'picture' }]);
});

test('a 4-page PDF fills the page cap, so an oversized second file is never sized or read', async () => {
  assert.equal(config.PAGE_CAP, 4);
  const files = {
    [`${FOLDER}page-1.pdf`]: pdfFile(4),
    [`${FOLDER}page-2.jpg`]: { ...jpgFile('2'), size: config.MAX_PAGE_BYTES + 1 },
  };
  const { db, bucket, model, run } = setup({ files });
  const result = await run();
  assert.equal(result.status, 'review');
  assert.deepEqual(result.cutPages, { read: 4 });
  assert.deepEqual(bucket.downloads, [`${FOLDER}page-1.pdf`]);
  assert.deepEqual(pagesSent(model.calls[0]).map(decoded), ['%PDF pages=4']);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1, countChecks: 1 });
});

test('an oversized file after a short PDF is listed, never downloaded, and the PDF is read', async () => {
  const files = {
    [`${FOLDER}page-1.pdf`]: pdfFile(1),
    [`${FOLDER}page-2.jpg`]: { ...jpgFile('2'), size: config.MAX_PAGE_BYTES + 1 },
  };
  const { db, bucket, model, run } = setup({ files });
  assert.equal((await run()).status, 'review');
  assert.deepEqual(bucket.downloads, [`${FOLDER}page-1.pdf`]);
  assert.deepEqual(pagesSent(model.calls[0]).map(decoded), ['%PDF pages=1']);
  assert.deepEqual(savedUnread(bucket), [{ page: 2, reason: 'too-large', source: 'picture' }]);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1, countChecks: 1 });
});

test('readPages never sends a download over maxBytes although its listed size is small', async () => {
  const bytes = pictureBytes('image/jpeg', 'AAAAAAAA');
  assert.equal(bytes.length, 11);
  const bucket = fakeBucket({
    [`${FOLDER}a.jpg`]: { bytes, contentType: 'image/jpeg', size: 1 },
  });
  const [files] = await bucket.getFiles({ prefix: FOLDER });
  const small = await readPages(files, { pdf: fakePdf, cap: 4, maxBytes: 10 });
  assert.deepEqual(small.parts, []);
  assert.deepEqual(small.unread, [{ page: 1, reason: 'too-large', source: 'picture' }]);
  assert.deepEqual(bucket.downloads, [`${FOLDER}a.jpg`]);
  // A download of exactly maxBytes is read.
  assert.equal((await readPages(files, { pdf: fakePdf, cap: 4, maxBytes: 11 })).parts.length, 1);
});

test('a page replaced by a larger file after the listing is never sent, and the sheet counts', async () => {
  const files = {
    [`${FOLDER}page-1.jpg`]: { bytes: Buffer.alloc(config.MAX_PAGE_BYTES + 1), contentType: 'image/jpeg', size: 1 },
  };
  const { db, bucket, model, run } = setup({ files });
  assert.equal((await run()).status, 'review');
  assert.deepEqual(savedUnread(bucket), [{ page: 1, reason: 'too-large', source: 'picture' }]);
  assert.equal(model.calls.length, 0);
  assert.equal(db.docs.get(USAGE).extractions, 1);
});

// ---- the usage count and its cap ------------------------------------------

test('each extraction adds 1 to the month\'s usage count, beside other counts', async () => {
  const { db, run } = setup({ usage: { extractions: 3, voices: 12 } });
  assert.equal((await run()).status, 'review');
  assert.deepEqual(db.docs.get(USAGE), { extractions: 4, voices: 12, countChecks: 1 });
});

test('at the monthly cap the model is never called and the sheet fails with cap', async () => {
  const cap = config.MONTHLY_EXTRACTION_CAP;
  const { db, bucket, model, run } = setup({ usage: { extractions: cap } });
  assert.deepEqual(await run(), { status: 'failed', failure: 'cap' });
  assert.equal(model.calls.length, 0);
  assert.equal(bucket.downloads.length, 0);
  assert.equal(bucket.store.has(RESULT), false);
  assert.deepEqual(db.docs.get(USAGE), { extractions: cap });
  assert.equal(db.docs.get(MATERIAL).status, 'failed');
  assert.equal(db.docs.get(MATERIAL).failure, 'cap');
});

test('the last extraction under the cap runs and reaches the cap', async () => {
  const cap = config.MONTHLY_EXTRACTION_CAP;
  const { db, model, run } = setup({ usage: { extractions: cap - 1 } });
  assert.equal((await run()).status, 'review');
  assert.equal(extractionCalls(model).length, 1);
  // The count call rides on the extraction that passed the cap, so it runs too.
  assert.equal(countCalls(model).length, 1);
  assert.deepEqual(db.docs.get(USAGE), { extractions: cap, countChecks: 1 });
});

test('a second delivery of the trigger neither calls the model again nor counts again', async () => {
  const { db, model, deps } = setup();
  await extractSheet({ uid: UID, sheetId: SHEET }, deps);
  // The material is in review now, and a redelivery of the create finds it so.
  const again = await extractSheet({ uid: UID, sheetId: SHEET }, deps);
  assert.deepEqual(again, { status: 'skipped' });
  assert.equal(extractionCalls(model).length, 1);
  assert.equal(countCalls(model).length, 1);
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1, countChecks: 1 });
});

test('a claimed sheet still extracting is not claimed twice', async () => {
  const { db, model, run } = setup({
    material: { kind: 'sheet', status: 'extracting', extractionStartedAt: NOW },
  });
  assert.deepEqual(await run(), { status: 'skipped' });
  assert.equal(model.calls.length, 0);
  assert.equal(db.docs.has(USAGE), false);
});

test('a material that is not a sheet waiting to start is skipped untouched', async () => {
  for (const material of [
    null,
    { kind: 'starter' },
    { kind: 'sample', sampleId: 'cafe' },
    { kind: 'sheet', status: 'review' },
    { kind: 'sheet', status: 'ready' },
    { kind: 'sheet', status: 'failed' },
  ]) {
    const { db, model, run } = setup({ material });
    assert.deepEqual(await run(), { status: 'skipped' }, JSON.stringify(material));
    assert.equal(model.calls.length, 0);
    assert.equal(db.docs.has(USAGE), false);
    assert.deepEqual(db.docs.get(MATERIAL), material || undefined);
  }
});

test('the usage month is the UTC month', () => {
  assert.equal(monthKey(new Date('2026-12-31T23:59:59Z')), '2026-12');
  assert.equal(monthKey(new Date('2027-01-01T00:00:00Z')), '2027-01');
});

// ---- the prompt ------------------------------------------------------------

test('with no prompt the sheet fails before any count or model call', async () => {
  const { db, model, run } = setup({ prompt: '' });
  assert.deepEqual(await run(), { status: 'failed', failure: 'no-prompt' });
  assert.equal(model.calls.length, 0);
  assert.equal(db.docs.has(USAGE), false);
});

test('the prompt is read from prompt.md by path, and a missing file reads as none', () => {
  assert.equal(readPromptFile(path.join(__dirname, 'fixtures', 'no-such-prompt.md')), null);
  assert.equal(readPromptFile(path.join(__dirname, 'fixtures', 'reply-te-form.json')), REPLY);
});

test('the system message is the prompt, then the contract', () => {
  const system = systemMessage(`${FAKE_PROMPT}\n\n`);
  assert.ok(system.startsWith(`${FAKE_PROMPT}\n\n## The lean contract\n\n`));
  assert.ok(system.endsWith(`${lean.CONTRACT}\n`));
});

// ---- the model client --------------------------------------------------------

test('the OpenRouter client sends the model, the key as a bearer token and a JSON reply format', async () => {
  const posts = [];
  const client = openRouterModel({
    key: 'test-key',
    httpPost: async (url, init) => {
      posts.push({ url, init });
      return { ok: true, status: 200, json: async () => ({ choices: [{ message: { content: REPLY } }] }) };
    },
  });
  const reply = await client.complete({
    model: config.EXTRACTOR_MODEL, system: 'S', content: [{ type: 'text', text: 'T' }], maxTokens: 10,
  });
  assert.equal(reply.text, REPLY);
  assert.equal(posts[0].url, config.PROVIDER_URL);
  assert.equal(posts[0].init.headers.Authorization, 'Bearer test-key');
  const body = JSON.parse(posts[0].init.body);
  assert.equal(body.model, config.EXTRACTOR_MODEL);
  assert.equal(body.max_tokens, 10);
  assert.deepEqual(body.response_format, { type: 'json_object' });
  assert.deepEqual(body.messages, [
    { role: 'system', content: 'S' },
    { role: 'user', content: [{ type: 'text', text: 'T' }] },
  ]);
});

test('the OpenRouter client maps a failed call to ExtractError and never echoes the key', async () => {
  const cases = [
    [async () => ({ ok: false, status: 500, json: async () => ({}) }), 'model'],
    [async () => { throw new Error('connect failed test-key'); }, 'model'],
    [async () => ({ ok: true, status: 200, json: async () => { throw new Error('x'); } }), 'model'],
    [async () => ({ ok: true, status: 200, json: async () => ({ choices: [] }) }), 'malformed', true],
    [async () => ({ ok: true, status: 200, json: async () => null }), 'malformed', true],
    [async () => ({ ok: true, status: 200, json: async () => ({ choices: [{ message: {} }] }) }),
      'malformed', false],
  ];
  for (const [httpPost, failure, noAnswer] of cases) {
    const client = openRouterModel({ key: 'test-key', httpPost });
    await assert.rejects(client.complete({ model: 'm', system: 's', content: [], maxTokens: 1 }), (e) => {
      assert.ok(e instanceof ExtractError);
      assert.deepEqual([e.failure, e.noAnswer], [failure, noAnswer]);
      assert.ok(!e.message.includes('test-key'));
      return true;
    });
  }
});

// ---- the codebase ------------------------------------------------------------

test('index.js loads an explicit list of trigger modules, never a test file', () => {
  const source = fs.readFileSync(path.join(__dirname, 'index.js'), 'utf8');
  const list = /const TRIGGER_MODULES = \[([^\]]*)\]/.exec(source);
  assert.ok(list, 'index.js names its trigger modules in TRIGGER_MODULES');
  assert.deepEqual(list[1].split(',').map((s) => s.trim().replace(/'/g, '')).filter(Boolean),
    ['voices.js', 'pictures.js', 'skills.js', 'reread.js']);
  assert.doesNotMatch(source, /readdirSync|\.test\.js'/);
});

test('on a demo project index.js exports no trigger and needs no npm package', () => {
  const saved = process.env.GCLOUD_PROJECT;
  process.env.GCLOUD_PROJECT = 'demo-habitcrafts';
  try {
    const file = require.resolve('./index.js');
    delete require.cache[file];
    assert.deepEqual(Object.keys(require(file)), []);
  } finally {
    if (saved === undefined) delete process.env.GCLOUD_PROJECT;
    else process.env.GCLOUD_PROJECT = saved;
  }
});

test('config.js names an OpenRouter model id, a page cap and a monthly cap', () => {
  assert.match(config.EXTRACTOR_MODEL, /^[a-z0-9-]+\/[^/\s]+$/);
  assert.ok(Number.isInteger(config.PAGE_CAP) && config.PAGE_CAP >= 1);
  assert.ok(Number.isInteger(config.MONTHLY_EXTRACTION_CAP) && config.MONTHLY_EXTRACTION_CAP >= 1);
  assert.equal(config.PROVIDER_KEY_SECRET, 'OPENROUTER_API_KEY');
});
