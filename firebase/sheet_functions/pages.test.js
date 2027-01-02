// Tests for the first read of a sheet with an unread page (plan
// 2027-01-01-sheet-upload-flow, Task 1.4, End state 4).
// Run: node --test firebase/sheet_functions/pages.test.js
//
// No network and no npm package: Firestore, Storage, the model and the PDF reader are fakes.
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const config = require('./config.js');
const lean = require('./lean.js');
const { extractSheet, pictureType, readPages, stampPages } = require('./extract.js');

const UID = 'u1';
const SHEET = 'sheet-1';
const MATERIAL = `users/${UID}/jp_materials/${SHEET}`;
const FOLDER = `users/${UID}/sheets/${SHEET}/`;
const RESULT = `${FOLDER}lean.json`;
const NOW = new Date('2027-01-05T10:00:00Z');
const USAGE = `users/${UID}/jp_usage/2027-01`;
const BOX = [0, 0, 1, 1];

// ---- fakes ---------------------------------------------------------------

/** A Firestore of one map. [steps] lists each readStep in write order. With [failSteps], a
 * plain update that holds a readStep throws. */
function fakeDb(initial, { failSteps = false } = {}) {
  const docs = new Map(Object.entries(initial));
  const steps = [];
  const snap = (p) => ({ exists: docs.has(p), data: () => structuredClone(docs.get(p)) });
  const update = (p, data) => {
    if (!docs.has(p)) throw new Error(`NOT_FOUND: ${p}`);
    docs.set(p, { ...docs.get(p), ...structuredClone(data) });
    if (data.readStep) steps.push(data.readStep);
  };
  return {
    docs,
    steps,
    doc: (p) => ({
      path: p,
      get: async () => snap(p),
      update: async (data) => {
        if (failSteps && data.readStep) throw new Error('UNAVAILABLE');
        update(p, data);
      },
    }),
    async runTransaction(fn) {
      const staged = [];
      const out = await fn({
        get: async (ref) => snap(ref.path),
        set: (ref, data) => staged.push(() => docs.set(ref.path, { ...docs.get(ref.path), ...data })),
        update: (ref, data) => staged.push(() => update(ref.path, data)),
      });
      staged.forEach((f) => f());
      return out;
    },
  };
}

function fakeBucket(files) {
  const store = new Map(Object.entries(files).map(([name, f]) => [`${FOLDER}${name}`, f]));
  const downloads = [];
  return {
    store,
    downloads,
    async getFiles({ prefix }) {
      return [[...store].filter(([name]) => name.startsWith(prefix)).map(([name, f]) => ({
        name,
        metadata: {
          contentType: f.contentType,
          size: String(f.size ?? f.bytes.length),
          ...(f.custom ? { metadata: f.custom } : {}),
        },
        async download() {
          downloads.push(name.slice(FOLDER.length));
          if (f.broken) throw new Error('the download failed');
          return [f.bytes];
        },
      }))];
    },
    file: (name) => ({
      async save(data, opts) { store.set(name, { bytes: Buffer.from(data), ...opts }); },
      async delete() { store.delete(name); },
    }),
  };
}

const fakePdf = {
  async pageCount(bytes) {
    const match = /^%PDF pages=(\d+)/.exec(bytes.toString());
    if (!match) throw new Error('not a PDF');
    return Number(match[1]);
  },
  async firstPages(bytes, n) { return Buffer.from(`%PDF pages=${n} cut`); },
};

const jpg = (tag, more = {}) => ({
  bytes: Buffer.concat([Buffer.from([0xff, 0xd8, 0xff]), Buffer.from(tag)]),
  contentType: 'image/jpeg',
  ...more,
});
const camera = (tag) => jpg(tag, { custom: { source: 'camera' } });
const pdf = (pages) => ({ bytes: Buffer.from(`%PDF pages=${pages}`), contentType: 'application/pdf' });
const badPdf = { bytes: Buffer.from('not a pdf'), contentType: 'application/pdf' };

/** One word on [page], in the part `{page}-a`. */
const word = (page, surface = 'みず') => ({
  kind: 'word', surface, kana: 'みず', en: 'water', part: `${page}-a`,
});
const part = (page) => ({ id: `${page}-a`, page, box: BOX, name: 'Words' });
/** A reply with one part and one word on each of [pages], and [unread] when given. */
const replyFor = (pages, unread) => ({
  sheets: [{ title: 'Drinks', parts: pages.map(part), items: pages.map((p) => word(p)) }],
  ...(unread ? { unread } : {}),
});

function setup(files, reply, { usage, failSteps, pdf: pdfReader = fakePdf, countPrompt = '' } = {}) {
  const db = fakeDb({
    [MATERIAL]: { kind: 'sheet', status: 'extracting' },
    ...(usage ? { [USAGE]: usage } : {}),
  }, { failSteps });
  const bucket = fakeBucket(files);
  const calls = [];
  const model = {
    async complete(args) {
      calls.push(args);
      return { text: JSON.stringify(reply) };
    },
  };
  const deps = { db, bucket, model, pdf: pdfReader, now: () => NOW, prompt: 'READ', countPrompt };
  return {
    db,
    bucket,
    calls,
    run: () => extractSheet({ uid: UID, sheetId: SHEET }, deps),
    saved: () => JSON.parse(bucket.store.get(RESULT).bytes.toString()),
  };
}

const texts = (call) => call.content.filter((c) => c.type === 'text').map((c) => c.text);

// ---- pages the server cannot open ------------------------------------------

test('page 1 does not open: pages 2 and 3 are read and keep their real numbers', async () => {
  const { db, calls, run, saved } = setup({
    'page-1.pdf': badPdf,
    'page-2.jpg': camera('two'),
    'page-3.pdf': pdf(1),
  }, replyFor([2, 3]));
  assert.equal((await run()).status, 'review');

  assert.equal(calls.length, 1);
  assert.deepEqual(calls[0].content.map((c) => c.type), ['text', 'text', 'image_url', 'text', 'file']);
  assert.deepEqual(texts(calls[0]).slice(1), ['The next file is page 2.', 'The next file is page 3.']);

  const doc = saved();
  assert.deepEqual(lean.errors(doc), []);
  assert.deepEqual(doc.unread, [{ page: 1, reason: 'damaged', source: 'pdf' }]);
  assert.deepEqual(doc.pages, [
    { page: 1, file: 'page-1.pdf', place: 1 },
    { page: 2, file: 'page-2.jpg', place: 1 },
    { page: 3, file: 'page-3.pdf', place: 1 },
  ]);
  assert.deepEqual(doc.sheets[0].parts.map((p) => [p.id, p.page]), [['2-a', 2], ['3-a', 3]]);
  assert.equal(db.docs.get(MATERIAL).status, 'review');
  assert.deepEqual(db.docs.get(USAGE), { extractions: 1 });
});

test('with one page sent, a model that counts from 1 still gives the real page', async () => {
  const reply = replyFor([1]);
  Object.assign(reply.sheets[0].parts[0], { pair: ['1-big', '1-small'] });
  reply.sheets[0].items = [
    { ...word(1), pairKey: '1-big', picture: { page: 1, box: [0, 0, 0.5, 0.5] } },
    { ...word(1, 'おちゃ'), pairKey: '1-small' },
  ];
  const { run, saved } = setup({ 'page-1.pdf': badPdf, 'page-2.jpg': jpg('two') }, reply);
  assert.equal((await run()).status, 'review');
  const [record] = saved().sheets;
  const [only] = record.parts;
  assert.equal(only.page, 2);
  assert.match(only.id, /^2-/);
  assert.ok(only.pair.every((key) => key.startsWith('2-')));
  assert.deepEqual(record.items.map((i) => i.part), [only.id, only.id]);
  assert.deepEqual(record.items.map((i) => i.pairKey), only.pair);
  assert.equal(record.items[0].picture.page, 2);
});

test('with one page sent, an unread entry for the damaged page never costs the good page', async () => {
  const files = { 'page-1.pdf': badPdf, 'page-2.jpg': camera('two') };
  const damaged = { page: 1, reason: 'damaged', source: 'pdf' };
  const good = setup(files, replyFor([2], [{ page: 1, reason: 'unclear' }]));
  assert.equal((await good.run()).status, 'review');
  assert.deepEqual(good.saved().unread, [damaged]);
  assert.deepEqual(good.saved().sheets[0].items.map((i) => i.part), ['2-a']);

  // The model cannot read page 2 either. It names both pages, or counts page 2 as page 1.
  for (const unread of [
    [{ page: 1, reason: 'unclear' }, { page: 2, reason: 'blurry' }],
    [{ page: 2, reason: 'blurry' }, { page: 1, reason: 'unclear' }],
    [{ page: 1, reason: 'blurry' }],
  ]) {
    const none = setup(files, { sheets: [], unread });
    assert.equal((await none.run()).status, 'review', JSON.stringify(unread));
    assert.deepEqual(none.saved().unread, [damaged, { page: 2, reason: 'blurry', source: 'photo' }]);
  }
});

test('with one page sent, a page that is both read and unread, or never sent, is refused', async () => {
  for (const reply of [
    replyFor([2], [{ page: 2, reason: 'blurry' }]),
    replyFor([1], [{ page: 1, reason: 'blurry' }]),
    replyFor([2], [{ page: 3, reason: 'blurry' }]),
  ]) {
    const { bucket, run } = setup({ 'page-1.pdf': badPdf, 'page-2.jpg': jpg('two') }, reply);
    assert.deepEqual(await run(), { status: 'failed', failure: 'invalid' }, JSON.stringify(reply));
    assert.equal(bucket.store.has(RESULT), false);
  }
});

test('a file that is too large is listed, never downloaded, and the other pages are read', async () => {
  const { bucket, run, saved } = setup({
    'page-1.jpg': jpg('one'),
    'page-2.jpg': camera('big'),
    'page-3.jpg': jpg('three'),
  }, replyFor([1, 3]));
  bucket.store.get(`${FOLDER}page-2.jpg`).size = config.MAX_PAGE_BYTES + 1;
  assert.equal((await run()).status, 'review');
  assert.deepEqual(saved().unread, [{ page: 2, reason: 'too-large', source: 'photo' }]);
  assert.deepEqual(bucket.downloads, ['page-1.jpg', 'page-3.jpg']);
});

test('a download that fails, or a picture file that holds no picture, is damaged', async () => {
  const heic = { bytes: Buffer.from('\0\0\0\x18ftypheic'), contentType: 'image/jpeg' };
  const { run, saved } = setup({
    'page-1.jpg': { ...jpg('one'), broken: true },
    'page-2.jpg': heic,
    'page-3.jpg': jpg('three'),
  }, replyFor([3]));
  assert.equal((await run()).status, 'review');
  assert.deepEqual(saved().unread, [
    { page: 1, reason: 'damaged', source: 'picture' },
    { page: 2, reason: 'damaged', source: 'picture' },
  ]);
});

test('pictureType reads the type from the bytes', () => {
  assert.equal(pictureType(jpg('x').bytes), 'image/jpeg');
  assert.equal(pictureType(Buffer.from('\x89PNG\r\n\x1a\nrest', 'latin1')), 'image/png');
  assert.equal(pictureType(Buffer.from('RIFF1234WEBPVP8 ')), 'image/webp');
  assert.equal(pictureType(Buffer.from('GIF89a')), 'image/gif');
  assert.equal(pictureType(Buffer.from('<html>')), null);
  assert.equal(pictureType(Buffer.alloc(0)), null);
});

test('a PDF of several pages after a damaged file is labeled with its real pages', async () => {
  const { calls, run, saved } = setup({ 'page-1.jpg': { ...jpg('x'), broken: true }, 'page-2.pdf': pdf(6) },
    replyFor([2, 3, 4]));
  const result = await run();
  assert.deepEqual(result.cutPages, { read: config.PAGE_CAP });
  assert.deepEqual(texts(calls[0]).slice(1), ['The next file is pages 2 to 4.']);
  assert.deepEqual(saved().pages.slice(1), [
    { page: 2, file: 'page-2.pdf', place: 1 },
    { page: 3, file: 'page-2.pdf', place: 2 },
    { page: 4, file: 'page-2.pdf', place: 3 },
  ]);
});

/** fakePdf, but the cut of a PDF that crosses the cap throws. */
const cannotCut = { ...fakePdf, firstPages: async () => { throw new Error('cannot cut'); } };

test('a PDF that cannot be cut takes one page number, and the next file is read', async () => {
  const bucket = fakeBucket({ 'page-1.pdf': pdf(6), 'page-2.jpg': jpg('two') });
  const [files] = await bucket.getFiles({ prefix: FOLDER });
  const out = await readPages(files, { pdf: cannotCut, cap: 4 });
  assert.deepEqual(out.unread, [{ page: 1, reason: 'damaged', source: 'pdf' }]);
  assert.deepEqual(out.parts.map((p) => p.pages), [[2]]);
  assert.deepEqual(out.sources, [
    { page: 1, file: 'page-1.pdf', place: 1 },
    { page: 2, file: 'page-2.jpg', place: 1 },
  ]);
  assert.equal(out.read, 2);
});

test('a PDF that cannot be cut after a good page costs only its own page number', async () => {
  const bucket = fakeBucket({
    'page-1.jpg': camera('one'),
    'page-2.pdf': pdf(6),
    'page-3.jpg': jpg('three'),
  });
  const [files] = await bucket.getFiles({ prefix: FOLDER });
  const out = await readPages(files, { pdf: cannotCut, cap: 4 });
  assert.deepEqual(out.unread, [{ page: 2, reason: 'damaged', source: 'pdf' }]);
  assert.deepEqual(out.parts.map((p) => p.pages), [[1], [3]]);
  assert.deepEqual(out.sources.map((s) => [s.page, s.file, s.place]), [
    [1, 'page-1.jpg', 1],
    [2, 'page-2.pdf', 1],
    [3, 'page-3.jpg', 1],
  ]);
});

test('a PDF that fits the cap is never cut, so a cut that fails costs it nothing', async () => {
  const bucket = fakeBucket({ 'page-1.pdf': pdf(4) });
  const [files] = await bucket.getFiles({ prefix: FOLDER });
  const out = await readPages(files, { pdf: cannotCut, cap: 4 });
  assert.deepEqual(out.unread, []);
  assert.deepEqual(out.parts.map((p) => p.pages), [[1, 2, 3, 4]]);
  assert.equal(out.cut, false);
});

test('a sheet whose PDF cannot be cut still reads its other page', async () => {
  const { calls, run, saved } = setup(
    { 'page-1.pdf': pdf(6), 'page-2.jpg': camera('two') }, replyFor([2]), { pdf: cannotCut });
  assert.equal((await run()).status, 'review');
  assert.deepEqual(texts(calls[0]).slice(1), ['The next file is page 2.']);
  assert.deepEqual(saved().unread, [{ page: 1, reason: 'damaged', source: 'pdf' }]);
  assert.deepEqual(saved().sheets[0].parts.map((p) => [p.id, p.page]), [['2-a', 2]]);
});

test('one file that starts at page 1 needs no label, so the request stays the one the eval scores', async () => {
  const { calls, run } = setup({ 'page-1.pdf': pdf(2) }, replyFor([1, 2]));
  assert.equal((await run()).status, 'review');
  assert.equal(texts(calls[0]).length, 1);
});

// ---- pages the model cannot read ---------------------------------------------

test('the model\'s unread pages join the server\'s, each with the source of its file', async () => {
  const { run, saved } = setup({
    'page-1.pdf': badPdf,
    'page-2.jpg': camera('two'),
    'page-3.jpg': jpg('three', { custom: { source: 'gallery' } }),
    'page-4.pdf': pdf(1),
  }, {
    sheets: [],
    unread: [
      { page: 4, reason: 'unclear' },
      { page: 3, reason: 'too-small', source: 'photo' },
      { page: 2, reason: 'blurry' },
      // The model never saw page 1. The server's own reason stands.
      { page: 1, reason: 'unclear' },
    ],
  });
  assert.equal((await run()).status, 'review');
  assert.deepEqual(saved().unread, [
    { page: 1, reason: 'damaged', source: 'pdf' },
    { page: 2, reason: 'blurry', source: 'photo' },
    { page: 3, reason: 'too-small', source: 'picture' },
    { page: 4, reason: 'unclear', source: 'pdf' },
  ]);
});

test('when the model lists every page as unread, the count call does not run', async () => {
  const files = { 'page-1.jpg': jpg('one'), 'page-2.jpg': jpg('two') };
  const none = setup(files, {
    sheets: [],
    unread: [{ page: 1, reason: 'blurry' }, { page: 2, reason: 'unclear' }],
  }, { countPrompt: 'COUNT' });
  assert.equal((await none.run()).status, 'review');
  assert.equal(none.calls.length, 1);
  assert.deepEqual(none.db.docs.get(USAGE), { extractions: 1 });

  // With a page that the model did read, the count call still runs.
  const some = setup(files, replyFor([1], [{ page: 2, reason: 'unclear' }]), { countPrompt: 'COUNT' });
  assert.equal((await some.run()).status, 'review');
  assert.equal(some.calls.length, 2);
  assert.deepEqual(some.db.docs.get(USAGE), { extractions: 1, countChecks: 1 });
});

test('a damaged page beside a page where the model finds nothing opens in review', async () => {
  const files = { 'page-1.pdf': badPdf, 'page-2.jpg': jpg('two') };
  const { db, calls, run, saved } = setup(files, { sheets: [] });
  assert.equal((await run()).status, 'review');
  assert.equal(calls.length, 1);
  assert.deepEqual(saved().sheets, []);
  assert.deepEqual(saved().unread, [{ page: 1, reason: 'damaged', source: 'pdf' }]);
  assert.equal(db.docs.get(MATERIAL).status, 'review');

  // With no unread page there is nothing to retake, so the sheet fails.
  const allRead = setup({ 'page-1.jpg': jpg('one') }, { sheets: [] });
  assert.deepEqual(await allRead.run(), { status: 'failed', failure: 'empty' });
});

test('a reply that is not an object fails as invalid', async () => {
  for (const reply of [null, 7, []]) {
    const { bucket, run } = setup({ 'page-1.jpg': jpg('one') }, reply);
    assert.deepEqual(await run(), { status: 'failed', failure: 'invalid' }, JSON.stringify(reply));
    assert.equal(bucket.store.has(RESULT), false);
  }
});

test('a reason that only the server may give reads as unclear from the model', async () => {
  const { run, saved } = setup({ 'page-1.jpg': jpg('one'), 'page-2.jpg': jpg('two') },
    replyFor([1], [{ page: 2, reason: 'damaged' }]));
  assert.equal((await run()).status, 'review');
  assert.deepEqual(saved().unread, [{ page: 2, reason: 'unclear', source: 'picture' }]);
});

test('page sources come from the server, never from the model', async () => {
  const reply = { ...replyFor([1]), pages: [{ page: 1, file: '../other.jpg', place: 9 }] };
  const { run, saved } = setup({ 'page-1.jpg': jpg('one') }, reply);
  assert.equal((await run()).status, 'review');
  assert.deepEqual(saved().pages, [{ page: 1, file: 'page-1.jpg', place: 1 }]);
});

test('a reply that names a page the model never got, or writes on an unread page, is refused', async () => {
  const files = { 'page-1.pdf': badPdf, 'page-2.jpg': jpg('two'), 'page-3.jpg': jpg('three') };
  for (const reply of [
    replyFor([1, 2]),
    replyFor([2, 3, 4]),
    replyFor([2], [{ page: 5, reason: 'blurry' }]),
    replyFor([2, 3], [{ page: 3, reason: 'blurry' }]),
  ]) {
    const { bucket, run } = setup(files, reply);
    assert.deepEqual(await run(), { status: 'failed', failure: 'invalid' }, JSON.stringify(reply));
    assert.equal(bucket.store.has(RESULT), false);
  }
});

/** A reply with one part and one word on each of [pages], where each part has the id [ids]
 * gives it and each word names the id of its own part. */
const replyWithIds = (pages, ids) => ({
  sheets: [{
    title: 'Drinks',
    parts: pages.map((page, n) => ({ ...part(page), id: ids[n] })),
    items: pages.map((page, n) => ({ ...word(page), part: ids[n] })),
  }],
});

test('a part id that the model repeats is refused, on two pages and on one', async () => {
  const files = { 'page-1.jpg': jpg('one'), 'page-2.jpg': jpg('two') };
  for (const [pages, ids, twice] of [
    [[1, 2], ['a', 'a'], '1-a'],
    [[2, 1], ['a', 'a'], '2-a'],
    [[1, 1], ['a', 'a'], '1-a'],
    [[1, 1], ['a', '1-a'], '1-a'],
    [[1, 1], ['1-a', 'a'], '1-a'],
  ]) {
    const reply = replyWithIds(pages, ids);
    const label = JSON.stringify([pages, ids]);
    const { bucket, run } = setup(files, reply);
    assert.deepEqual(await run(), { status: 'failed', failure: 'invalid' }, label);
    assert.equal(bucket.store.has(RESULT), false, label);
    const found = lean.errors(stampPages(structuredClone(reply), [1, 2]));
    assert.ok(found.includes(`sheet 0 part 1: part id '${twice}' twice`), `${label}: ${found.join('; ')}`);
  }
});

test('part ids with no page number that differ keep each word on its own page', async () => {
  const { run, saved } = setup(
    { 'page-1.jpg': jpg('one'), 'page-2.jpg': jpg('two') }, replyWithIds([1, 2], ['a', 'b']));
  assert.equal((await run()).status, 'review');
  const [record] = saved().sheets;
  assert.deepEqual(record.parts.map((p) => [p.id, p.page]), [['1-a', 1], ['2-b', 2]]);
  assert.deepEqual(record.items.map((i) => i.part), ['1-a', '2-b']);
});

test('a picture on a page the model never got costs only the picture', async () => {
  const reply = replyFor([2, 3]);
  reply.sheets[0].items[0].picture = { page: 1, box: BOX };
  const { run, saved } = setup(
    { 'page-1.pdf': badPdf, 'page-2.jpg': jpg('two'), 'page-3.jpg': jpg('three') }, reply);
  assert.equal((await run()).status, 'review');
  assert.equal(saved().sheets[0].items[0].picture, undefined);
});

// ---- a sheet with no readable page ------------------------------------------

test('a sheet with no readable page goes to review with its unread list, and counts as a read', async () => {
  const { db, bucket, calls, run, saved } = setup(
    { 'page-1.pdf': badPdf, 'page-2.jpg': camera('big') }, null, { usage: { extractions: 3 } });
  bucket.store.get(`${FOLDER}page-2.jpg`).size = config.MAX_PAGE_BYTES + 1;
  assert.equal((await run()).status, 'review');
  assert.equal(calls.length, 0);
  assert.deepEqual(saved(), {
    sheets: [],
    unread: [
      { page: 1, reason: 'damaged', source: 'pdf' },
      { page: 2, reason: 'too-large', source: 'photo' },
    ],
    pages: [
      { page: 1, file: 'page-1.pdf', place: 1 },
      { page: 2, file: 'page-2.jpg', place: 1 },
    ],
  });
  assert.equal(db.docs.get(MATERIAL).status, 'review');
  assert.deepEqual(db.docs.get(USAGE), { extractions: 4 });
});

test('a sheet with no readable page still stops at the monthly cap', async () => {
  const { run } = setup({ 'page-1.pdf': badPdf }, null,
    { usage: { extractions: config.MONTHLY_EXTRACTION_CAP } });
  assert.deepEqual(await run(), { status: 'failed', failure: 'cap' });
});

test('an empty folder fails as no-pages and does not count', async () => {
  const { db, run } = setup({ 'retakes/new.jpg': jpg('new') }, null);
  assert.deepEqual(await run(), { status: 'failed', failure: 'no-pages' });
  assert.equal(db.docs.has(USAGE), false);
});

// ---- the progress -----------------------------------------------------------

test('readStep moves through reading, finding and building as each stage starts', async () => {
  const { db, calls, run } = setup({ 'page-1.jpg': jpg('one') }, replyFor([1]));
  const seen = [];
  const push = calls.push.bind(calls);
  calls.push = (args) => { seen.push([...db.steps]); return push(args); };
  assert.equal((await run()).status, 'review');
  // The model call starts in `finding`, so `building` comes only after the reply.
  assert.deepEqual(seen, [['reading', 'finding']]);
  assert.deepEqual(db.steps, ['reading', 'finding', 'building']);
});

test('a failed readStep write never fails the sheet', async () => {
  const { db, run } = setup({ 'page-1.jpg': jpg('one') }, replyFor([1]), { failSteps: true });
  assert.equal((await run()).status, 'review');
  assert.equal(db.docs.get(MATERIAL).status, 'review');
});
