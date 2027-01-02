// Tests for the reread of one unread page (plan 2027-01-01-sheet-upload-flow, Task 1.4, End
// state 5).
// Run: node --test firebase/sheet_functions/reread.test.js
//
// No network and no npm package: Firestore, Storage, the model and the PDF reader are fakes.
// fixtures/reread_page.json is a saved reread of page 2, which the app's tests read too.
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const config = require('./config.js');
const lean = require('./lean.js');
const { ExtractError, openRouterModel } = require('./extract.js');
const {
  REREAD_DEADLINE_MS, RESERVATION_MS, RereadError, countPath, rereadPage, rereadPath,
} = require('./reread.js');

const UID = 'u1';
const SHEET = 'sheet-1';
const MATERIAL = `users/${UID}/jp_materials/${SHEET}`;
const COUNT = `users/${UID}/jp_usage/sheet-${SHEET}`;
const FOLDER = `users/${UID}/sheets/${SHEET}/`;
const LEAN = `${FOLDER}lean.json`;
const RETAKE = `${FOLDER}retakes/page-2-try-1.jpg`;
const NOW = new Date('2027-01-05T10:00:00Z');
const FIXTURE = JSON.parse(fs.readFileSync(path.join(__dirname, 'fixtures', 'reread_page.json'), 'utf8'));
const RESULT = rereadPath(UID, SHEET, 2);

// The first read's result: page 1 is good, and pages 2 and 3 are unread.
const SHEET_DOC = {
  sheets: [{
    id: SHEET,
    parts: [{ id: '1-a', page: 1, box: [0, 0, 1, 1], name: 'Words' }],
    items: [{ kind: 'word', surface: 'ねこ', kana: 'ねこ', en: 'cat', part: '1-a' }],
  }],
  unread: [
    { page: 2, reason: 'blurry', source: 'photo' },
    { page: 3, reason: 'damaged', source: 'pdf' },
  ],
  pages: [1, 2, 3].map((page) => ({ page, file: `page-${page}.jpg`, place: 1 })),
};

// ---- fakes ---------------------------------------------------------------

function fakeDb(initial) {
  const docs = new Map(Object.entries(initial));
  const snap = (p) => ({ exists: docs.has(p), data: () => structuredClone(docs.get(p)) });
  return {
    docs,
    writes: [],
    doc: (p) => ({ path: p, get: async () => snap(p) }),
    async runTransaction(fn) {
      const staged = [];
      const out = await fn({
        get: async (ref) => snap(ref.path),
        set: (ref, data) => staged.push([ref.path, structuredClone(data)]),
      });
      for (const [p, data] of staged) {
        this.writes.push(p);
        docs.set(p, data);
      }
      return out;
    },
  };
}

function fakeBucket(files) {
  const store = new Map(Object.entries(files));
  const downloads = [];
  const download = (name) => async () => {
    downloads.push(name);
    if (!store.has(name)) throw Object.assign(new Error('not found'), { code: 404 });
    return [store.get(name).bytes];
  };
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
        download: download(name),
      }))];
    },
    file: (name) => ({
      download: download(name),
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
};

const json = (doc) => ({ bytes: Buffer.from(JSON.stringify(doc)), contentType: 'application/json' });
const jpg = (more = {}) => ({
  bytes: Buffer.concat([Buffer.from([0xff, 0xd8, 0xff]), Buffer.from('new page')]),
  contentType: 'image/jpeg',
  custom: { source: 'camera' },
  ...more,
});
const pdf = (pages) => ({ bytes: Buffer.from(`%PDF pages=${pages}`), contentType: 'application/pdf' });

/** The model's reply for the fixture: its record, with no page sources. */
const GOOD = { sheets: [{ ...FIXTURE.sheets[0], id: 'from-the-model' }] };
const STILL_BLURRY = { sheets: [], unread: [{ page: 2, reason: 'blurry' }] };

/** A world where page 2 is unread and its retake is uploaded. [answer] is the model's reply:
 * a document, a text, an Error to throw, 'hang', or a function that gives one of these. */
function world({ answer = GOOD, material = { kind: 'sheet', status: 'review' }, count, files, cfg } = {}) {
  const db = fakeDb({
    ...(material ? { [MATERIAL]: material } : {}),
    ...(count ? { [COUNT]: count } : {}),
  });
  const bucket = fakeBucket({ [LEAN]: json(SHEET_DOC), [RETAKE]: jpg(), ...files });
  const calls = [];
  const clock = { now: NOW };
  const model = {
    async complete(args) {
      calls.push(args);
      const value = typeof answer === 'function' ? answer() : answer;
      if (value === 'hang') return new Promise(() => {});
      if (value instanceof Error) throw value;
      return { text: typeof value === 'string' ? value : JSON.stringify(value) };
    },
  };
  const deps = { db, bucket, model, pdf: fakePdf, now: () => clock.now, prompt: 'READ', config: cfg };
  const auth = { uid: UID, token: { firebase: { sign_in_provider: 'password' } } };
  return {
    db,
    bucket,
    calls,
    clock,
    count: () => db.docs.get(COUNT),
    run: (data = {}, who = auth) => rereadPage(
      { auth: who, data: { sheetId: SHEET, page: 2, file: 'page-2-try-1.jpg', ...data } }, deps),
  };
}

/** [promise] rejects with [code] and [reason], and with [cause] when one is given. */
async function refused(promise, code, reason, cause) {
  await assert.rejects(promise, (e) => {
    assert.ok(e instanceof RereadError, e.stack);
    assert.deepEqual([e.code, e.reason], [code, reason]);
    if (cause) assert.equal(e.cause, cause);
    return true;
  });
}

/** Nothing was reserved, read by the model or saved. */
function untouched(w) {
  assert.equal(w.calls.length, 0);
  assert.deepEqual(w.db.writes, []);
  assert.equal(w.bucket.store.has(RESULT), false);
}

// ---- a good reread -----------------------------------------------------------

test('a good reread saves one file for the page, returns the same data and uses one retake', async () => {
  const w = world();
  const before = Buffer.from(w.bucket.store.get(LEAN).bytes);
  const result = await w.run();

  assert.deepEqual(result, FIXTURE);
  assert.deepEqual(JSON.parse(w.bucket.store.get(RESULT).bytes.toString()), result);
  assert.deepEqual(w.count(),
    { retakesUsed: 1, reservation: null, pages: {}, unanswered: 0, unansweredDay: '2027-01-05' });

  // The request carries the one new file with its real page number.
  assert.equal(w.calls.length, 1);
  assert.equal(w.calls[0].model, config.EXTRACTOR_MODEL);
  assert.ok(w.calls[0].system.includes(lean.CONTRACT));
  assert.deepEqual(w.calls[0].content.map((c) => c.type), ['text', 'text', 'image_url']);
  assert.equal(w.calls[0].content[1].text, 'The next file is page 2.');

  // The other pages, the status and the month's count stay as they are.
  assert.deepEqual(w.bucket.store.get(LEAN).bytes, before);
  assert.deepEqual(w.db.docs.get(MATERIAL), { kind: 'sheet', status: 'review' });
  assert.deepEqual(new Set(w.db.writes), new Set([COUNT]));
});

test('the shared example is a valid result with each entry kind, a note, a pair and its source', () => {
  assert.deepEqual(lean.errors(FIXTURE), []);
  const [record, ...more] = FIXTURE.sheets;
  assert.equal(more.length, 0);
  for (const f of ['notes', 'items', 'examples', 'patterns', 'tables']) assert.ok(record[f].length, f);
  assert.equal(record.parts.filter((p) => p.pair).length, 1);
  assert.ok(record.parts.every((p) => p.page === 2 && p.id.startsWith('2-')));
  assert.deepEqual(FIXTURE.pages, [{ page: 2, file: 'retakes/page-2-try-1.jpg', place: 1 }]);
});

test('a model that counts the page from 1 still gives the real page in every place', async () => {
  const text = JSON.stringify(GOOD).replaceAll('"page":2', '"page":1').replaceAll('"2-', '"1-');
  const w = world({ answer: text });
  const result = await w.run();
  const [record] = result.sheets;
  assert.deepEqual(lean.errors(result), []);
  assert.ok(record.parts.every((p) => p.page === 2 && p.id.startsWith('2-')));
  assert.equal(record.items[0].picture.page, 2);
  assert.ok(record.items.every((i) => i.pairKey.startsWith('2-')));
});

test('a reply of several records becomes one record', async () => {
  const [record] = GOOD.sheets;
  const { examples, notes, ...rest } = record;
  const w = world({ answer: { sheets: [
    { ...rest, parts: record.parts.filter((p) => p.id !== '2-b'), patterns: [] },
    { parts: record.parts.filter((p) => p.id === '2-b'), examples, notes },
  ] } });
  const result = await w.run();
  assert.equal(result.sheets.length, 1);
  assert.equal(result.sheets[0].id, SHEET);
  assert.equal(result.sheets[0].parts.length, 3);
  assert.deepEqual(result.sheets[0].examples, examples);
  assert.deepEqual(result.sheets[0].notes, notes);
});

test('a saved good result is returned and nothing is read, also with no retake left', async () => {
  const w = world({ count: { retakesUsed: 2, reservation: null, pages: {}, unanswered: 0 },
    files: { [RESULT]: json(FIXTURE) } });
  assert.deepEqual(await w.run(), FIXTURE);
  assert.equal(w.calls.length, 0);
  assert.deepEqual(w.db.writes, []);
  assert.ok(!w.bucket.downloads.includes(RETAKE));
});

test('a saved result that is not valid is read again', async () => {
  const w = world({ files: { [RESULT]: json({ sheets: [] }) } });
  assert.deepEqual(await w.run(), FIXTURE);
  assert.equal(w.calls.length, 1);
});

test('a result saved by another call while this one reserved is returned, and costs no retake', async () => {
  const w = world();
  const transaction = w.db.runTransaction.bind(w.db);
  w.db.runTransaction = async (fn) => {
    w.bucket.store.set(RESULT, json(FIXTURE));
    return transaction(fn);
  };
  assert.deepEqual(await w.run(), FIXTURE);
  assert.equal(w.calls.length, 0);
  assert.equal(w.count().retakesUsed, 0);
  assert.equal(w.count().reservation, null);
  assert.equal(w.count().unanswered, 0);
});

// ---- what is checked before a retake is used ----------------------------------

test('a material of another kind is refused before any reservation or model call', async () => {
  for (const kind of ['starter', 'sample', undefined]) {
    const w = world({ material: { kind, status: 'review' } });
    await refused(w.run(), 'failed-precondition', 'not-a-sheet');
    untouched(w);
  }
});

test('only a sheet in review is read again', async () => {
  for (const status of ['extracting', 'failed', 'ready', undefined]) {
    const w = world({ material: { kind: 'sheet', status } });
    await refused(w.run(), 'failed-precondition', 'not-in-review');
    untouched(w);
  }
  const gone = world({ material: null });
  await refused(gone.run(), 'not-found', 'no-sheet');
  untouched(gone);
});

test('only the owner, signed in with a real account, reads a page again', async () => {
  for (const who of [null, {}, { uid: '' },
    { uid: UID, token: { firebase: { sign_in_provider: 'anonymous' } } }]) {
    const w = world();
    await refused(w.run({}, who), 'unauthenticated', 'sign-in');
    untouched(w);
  }
  // Another account finds no such sheet under its own folder.
  const w = world();
  await refused(w.run({}, { uid: 'u2', token: { firebase: { sign_in_provider: 'password' } } }),
    'not-found', 'no-sheet');
  untouched(w);
});

test('a page that is not unread, or a name that is no base name, is refused', async () => {
  for (const [data, code, reason] of [
    [{ page: 1 }, 'failed-precondition', 'page-not-unread'],
    [{ page: 4 }, 'failed-precondition', 'page-not-unread'],
    [{ page: 0 }, 'invalid-argument', 'request'],
    [{ page: '2' }, 'invalid-argument', 'request'],
    [{ page: config.PAGE_CAP + 1 }, 'invalid-argument', 'request'],
    [{ sheetId: 'a/b' }, 'invalid-argument', 'request'],
    [{ sheetId: undefined }, 'invalid-argument', 'request'],
    [{ file: '../page-1.jpg' }, 'invalid-argument', 'request'],
    [{ file: 'retakes/page-2-try-1.jpg' }, 'invalid-argument', 'request'],
    [{ file: '..' }, 'invalid-argument', 'request'],
    [{ file: 'missing.jpg' }, 'failed-precondition', 'no-file'],
    // The start of a real name is not that file.
    [{ file: 'page-2-try-1' }, 'failed-precondition', 'no-file'],
  ]) {
    const w = world();
    await refused(w.run(data), code, reason);
    untouched(w);
  }
});

test('a file of a wrong type or size, one that does not open, or a longer PDF uses no retake', async () => {
  for (const [name, file, reason] of [
    ['a.docx', { bytes: Buffer.from('PK'), contentType: 'application/msword' }, 'file-type'],
    ['a.jpg', jpg({ size: config.MAX_PAGE_BYTES + 1 }), 'too-large'],
    ['a.jpg', jpg({ bytes: Buffer.from('<html>') }), 'damaged'],
    ['a.pdf', { bytes: Buffer.from('junk'), contentType: 'application/pdf' }, 'damaged'],
    ['a.pdf', pdf(2), 'pdf-pages'],
  ]) {
    const w = world({ files: { [`${FOLDER}retakes/${name}`]: file } });
    await refused(w.run({ file: name }), 'invalid-argument', reason);
    untouched(w);
  }
});

// ---- the count -----------------------------------------------------------------

test('a sheet gets 2 retakes, and a third is refused with no model call', async () => {
  const w = world({ answer: STILL_BLURRY });
  await w.run();
  await w.run({ page: 3 });
  assert.equal(w.count().retakesUsed, 2);
  await refused(w.run(), 'resource-exhausted', 'no-retakes');
  assert.equal(w.calls.length, 2);
  assert.equal(w.count().retakesUsed, 2);
});

test('a page that is still not readable uses a retake, saves no file and keeps the new reason', async () => {
  const w = world({ answer: { sheets: [], unread: [{ page: 2, reason: 'too-small' }] },
    files: { [`${FOLDER}retakes/new.pdf`]: pdf(1) } });
  const unread = { page: 2, reason: 'too-small', source: 'pdf' };
  assert.deepEqual(await w.run({ file: 'new.pdf' }), { sheets: [], unread: [unread] });
  assert.equal(w.bucket.store.has(RESULT), false);
  assert.deepEqual(w.count(), {
    retakesUsed: 1,
    reservation: null,
    pages: { 2: { reason: 'too-small', source: 'pdf' } },
    unanswered: 0,
    unansweredDay: '2027-01-05',
  });
});

/** GOOD with the ids of its parts 2-a and 2-b changed to [ids], in the entries too. */
function withPartIds(ids) {
  const names = { '2-a': ids[0], '2-b': ids[1] };
  const renamed = (id) => names[id] ?? id;
  const doc = structuredClone(GOOD);
  const [record] = doc.sheets;
  for (const part of record.parts) part.id = renamed(part.id);
  for (const field of ['items', 'examples', 'patterns', 'tables']) {
    for (const entry of record[field]) entry.part = renamed(entry.part);
  }
  return doc;
}

test('part ids with no page number are valid when they differ, so only a repeat is refused', async () => {
  const w = world({ answer: withPartIds(['a', 'b']) });
  const result = await w.run();
  assert.deepEqual(lean.errors(result), []);
  assert.deepEqual(result.sheets[0].parts.map((p) => p.id), ['2-a', '2-b', '2-c']);
  assert.deepEqual(result.sheets[0].examples.map((e) => e.part), ['2-b']);
});

test('an empty, broken or refused answer uses a retake and reads as unclear', async () => {
  const wrongBox = structuredClone(GOOD);
  wrongBox.sheets[0].parts[0].box = [0, 0, 2, 1];
  const { examples, patterns, ...rest } = withPartIds(['a', 'a']).sheets[0];
  // The same part id in each of the records that the function joins.
  const repeatInRecords = { sheets: [
    { ...rest, parts: rest.parts.filter((p) => p !== rest.parts[1]) },
    { parts: [rest.parts[1]], examples, patterns },
  ] };
  for (const answer of [
    'I could not read it.',
    '',
    '[]',
    '{"sheets": {}}',
    '{"sheets": [null]}',
    '{"sheets": []}',
    '{"sheets": [{"notes": ["Only a tip."]}]}',
    wrongBox,
    // A part id that the model repeats, with or without the page number.
    withPartIds(['a', 'a']),
    withPartIds(['a', '2-a']),
    withPartIds(['2-a', 'a']),
    withPartIds(['2-a', '2-a']),
    repeatInRecords,
    // Entries beside an unread mark are a guess, so none is kept.
    { ...GOOD, unread: [{ page: 2, reason: 'damaged' }] },
    new ExtractError('malformed', 'the model reply holds no message text'),
  ]) {
    const w = world({ answer });
    const result = await w.run();
    assert.deepEqual(result, { sheets: [], unread: [{ page: 2, reason: 'unclear', source: 'photo' }] },
      typeof answer === 'object' ? JSON.stringify(answer) : String(answer));
    assert.deepEqual(w.count().pages, { 2: { reason: 'unclear', source: 'photo' } });
    assert.equal(w.count().retakesUsed, 1);
    assert.equal(w.count().reservation, null);
    assert.equal(w.bucket.store.has(RESULT), false);
  }
});

test('a field that is no list, in a reply of several records, reads as unclear', async () => {
  const [record] = GOOD.sheets;
  // The model counts from 1, so a join of this item would save its picture on page 1.
  const item = { kind: 'word', surface: '水', kana: 'みず', en: 'water', part: '2-b',
    picture: { page: 1, box: [0, 0, 0.5, 0.5] } };
  const control = world({ answer: { sheets: [record, { items: [item] }] } });
  assert.equal((await control.run()).sheets[0].items.at(-1).picture.page, 2);

  for (const sheets of [
    [record, { items: item }],
    [{ items: item }, record],
  ]) {
    const w = world({ answer: { sheets } });
    assert.deepEqual(await w.run(),
      { sheets: [], unread: [{ page: 2, reason: 'unclear', source: 'photo' }] });
    assert.equal(w.bucket.store.has(RESULT), false);
  }
});

test('a provider reply with no message gives the retake back, and one with no text uses it', async () => {
  const failure = async (reply) => {
    const client = openRouterModel({
      key: 'k', httpPost: async () => ({ ok: true, status: 200, json: async () => reply }),
    });
    return client.complete({ model: 'm', system: 's', content: [], maxTokens: 1 }).catch((e) => e);
  };
  const silent = world({ answer: await failure({ choices: [] }) });
  await refused(silent.run(), 'unavailable', 'no-answer');
  assert.equal(silent.count().retakesUsed, 0);
  assert.equal(silent.count().unanswered, 1);
  assert.deepEqual(silent.count().pages, {});

  const empty = world({ answer: await failure({ choices: [{ message: { content: null } }] }) });
  assert.equal((await empty.run()).unread[0].reason, 'unclear');
  assert.equal(empty.count().retakesUsed, 1);
  assert.equal(empty.count().unanswered, 0);
});

test('a good reread takes the page\'s old reason out and keeps the other page\'s', async () => {
  const other = { reason: 'blurry', source: 'pdf' };
  const w = world({ count: { retakesUsed: 1, reservation: null, unanswered: 0,
    pages: { 2: { reason: 'unclear', source: 'photo' }, 3: other } } });
  await w.run();
  assert.deepEqual(w.count().pages, { 3: other });
  assert.equal(w.count().retakesUsed, 2);
});

test('a call with no answer gives the retake back, and the sixth in a day is refused', async () => {
  assert.equal(config.MAX_UNANSWERED_PER_DAY, 5);
  const outage = new ExtractError('model', 'the model call returned HTTP 503');
  let answer = outage;
  const w = world({ answer: () => answer });
  for (let n = 1; n <= config.MAX_UNANSWERED_PER_DAY; n += 1) {
    await refused(w.run(), 'unavailable', 'no-answer', outage);
    assert.equal(w.count().retakesUsed, 0);
    assert.equal(w.count().reservation, null);
    assert.equal(w.count().unanswered, n);
  }
  answer = GOOD;
  await refused(w.run(), 'resource-exhausted', 'day-limit');
  assert.equal(w.calls.length, config.MAX_UNANSWERED_PER_DAY);

  w.clock.now = new Date('2027-01-06T00:00:01Z');
  assert.deepEqual(await w.run(), FIXTURE);
  assert.equal(w.count().retakesUsed, 1);
});

test('a call past its deadline is a call with no answer', async () => {
  const w = world({ answer: 'hang', cfg: { REREAD_DEADLINE_MS: 20 } });
  await refused(w.run(), 'unavailable', 'no-answer');
  assert.equal(w.count().retakesUsed, 0);
  assert.equal(w.count().unanswered, 1);
});

// ---- the reservation -----------------------------------------------------------

test('a live reservation refuses a second call, and it holds the page and its expiry', async () => {
  const w = world({ answer: 'hang', cfg: { REREAD_DEADLINE_MS: 100 } });
  const first = w.run();
  while (!w.calls.length) await new Promise(setImmediate);
  const held = w.count().reservation;
  assert.equal(held.page, 2);
  assert.equal(held.expiresAt.getTime(), NOW.getTime() + RESERVATION_MS);
  await refused(w.run(), 'failed-precondition', 'reading');
  // One slot for the sheet: another page waits too.
  await refused(w.run({ page: 3 }), 'failed-precondition', 'reading');
  assert.equal(w.calls.length, 1);
  await refused(first, 'unavailable', 'no-answer');
});

test('an expired reservation is replaced, and counts as a call with no answer', async () => {
  const held = (counted) => ({
    retakesUsed: counted ? 1 : 0,
    // Firestore gives a stored date back as a Timestamp.
    reservation: { id: 'old', page: 3, counted, expiresAt: { toMillis: () => NOW.getTime() - 1 } },
    pages: {},
    unanswered: 0,
  });
  const lost = withTimestamps(world({ count: held(false), answer: STILL_BLURRY }));
  await lost.run();
  assert.equal(lost.count().retakesUsed, 1);
  assert.equal(lost.count().unanswered, 1);

  const answered = withTimestamps(world({ count: held(true), answer: STILL_BLURRY }));
  await answered.run();
  assert.equal(answered.count().retakesUsed, 2);
  assert.equal(answered.count().unanswered, 0);
});

/** [w], whose snapshots keep a fake Timestamp, which structuredClone cannot copy. */
function withTimestamps(w) {
  const { docs } = w.db;
  const snap = (p) => ({ exists: docs.has(p), data: () => ({ ...docs.get(p) }) });
  w.db.doc = (p) => ({ path: p, get: async () => snap(p) });
  w.db.runTransaction = async (fn) => {
    const staged = [];
    const out = await fn({
      get: async (ref) => snap(ref.path),
      set: (ref, data) => staged.push([ref.path, data]),
    });
    staged.forEach(([p, data]) => docs.set(p, data));
    return out;
  };
  return w;
}

test('the retake counts when the model answers, before the result is saved', async () => {
  const w = world();
  let atSave;
  const file = w.bucket.file;
  w.bucket.file = (name) => ({
    ...file(name),
    async save(...args) {
      atSave = w.count();
      return file(name).save(...args);
    },
  });
  await w.run();
  // The result file lands while the reservation still holds the page.
  assert.equal(atSave.retakesUsed, 1);
  assert.equal(atSave.reservation.page, 2);
  assert.equal(w.count().retakesUsed, 1);
});

test('a save that fails ends the reservation and the answered call stays counted', async () => {
  const w = world();
  const file = w.bucket.file;
  const outage = new Error('UNAVAILABLE');
  w.bucket.file = (name) => ({ ...file(name), async save() { throw outage; } });
  await refused(w.run(), 'internal', 'not-saved', outage);
  assert.equal(w.count().retakesUsed, 1);
  assert.equal(w.count().reservation, null);
});

test('a result that saved is returned although the last count write fails', async () => {
  const w = world();
  const transaction = w.db.runTransaction.bind(w.db);
  let n = 0;
  w.db.runTransaction = async (fn) => {
    n += 1;
    if (n === 3) throw new Error('UNAVAILABLE');
    return transaction(fn);
  };
  assert.deepEqual(await w.run(), FIXTURE);
  assert.equal(w.count().retakesUsed, 1);
});

// ---- a material deleted during the call ------------------------------------------

test('a material deleted during the model call leaves no result and no retake file', async () => {
  for (const answer of [GOOD, STILL_BLURRY, new ExtractError('model', 'no answer')]) {
    let w;
    w = world({
      answer: () => {
        w.db.docs.delete(MATERIAL);
        return answer;
      },
    });
    await refused(w.run(), 'not-found', 'no-sheet');
    assert.equal(w.bucket.store.has(RESULT), false);
    assert.equal(w.bucket.store.has(RETAKE), false);
  }
});

test('an account deleted during the model call gets no count document back', async () => {
  let w;
  w = world({
    answer: () => {
      w.db.docs.clear();
      return GOOD;
    },
  });
  await refused(w.run(), 'not-found', 'no-sheet');
  assert.equal(w.db.docs.size, 0);
});

// ---- the codebase ------------------------------------------------------------

test('the path of the count is one the rules keep from every client', () => {
  assert.equal(countPath(UID, SHEET), COUNT);
  const rules = fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8');
  assert.match(rules,
    /match \/users\/\{uid\}\/jp_usage\/\{month\} \{\s*allow read: if jpOwner\(uid\);\s*allow write: if false;/);
});

test('the deadline ends inside the timeout, and a reservation outlasts the call', () => {
  const source = fs.readFileSync(path.join(__dirname, 'reread.js'), 'utf8');
  const timeouts = [...source.matchAll(/timeoutSeconds:\s*(\d+)/g)];
  assert.equal(timeouts.length, 1);
  const timeoutMs = Number(timeouts[0][1]) * 1000;
  assert.ok(REREAD_DEADLINE_MS < timeoutMs);
  assert.ok(RESERVATION_MS > timeoutMs);
});

test('the callable\'s memory holds one page at the size cap', () => {
  // The estimate of extract.test.js, for one page: the file, its base64, a two-byte JSON
  // body and its UTF-8 bytes, over a 256 MiB baseline.
  const source = fs.readFileSync(path.join(__dirname, 'reread.js'), 'utf8');
  const [, mib] = source.match(/memory:\s*'(\d+)MiB'/);
  const raw = config.MAX_PAGE_BYTES / (1024 * 1024);
  assert.ok(Number(mib) >= raw + 4 * ((raw * 4) / 3) + 256);
});

test('the callable logs the cause of a refusal beside its code and reason', () => {
  const source = fs.readFileSync(path.join(__dirname, 'reread.js'), 'utf8');
  const [, fields] = source.match(/logger\.warn\('rereadSheetPage refused', \{([^}]*)\}/);
  assert.match(fields, /code: err\.code/);
  assert.match(fields, /reason: err\.reason/);
  assert.match(fields, /cause: err\.cause && err\.cause\.message/);
});

test('the module loads with no npm package, and its callable stays out of its plain exports', () => {
  const mod = require('./reread.js');
  assert.ok(!Object.keys(mod).includes('triggers'));
  const source = fs.readFileSync(path.join(__dirname, 'reread.js'), 'utf8');
  const top = source.slice(0, source.indexOf('function buildTriggers'));
  assert.doesNotMatch(top, /require\('firebase-(functions|admin)/);
  assert.match(source, /rereadSheetPage: onCall\(/);
});
