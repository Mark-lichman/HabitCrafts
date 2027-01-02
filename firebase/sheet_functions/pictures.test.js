// Tests for the sheet pictures (plan 2026-12-16-sheet-upload-and-extraction, Task 7, D5,
// PIN-5, End state 7).
// Run: node --test firebase/sheet_functions/pictures.test.js
//
// No network and no npm package (PIN-16): Firestore, Storage, the page renderer, the
// cropper and pdf-lib are fakes.
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const config = require('./config.js');
const {
  MAX_CROPS_PER_SHEET,
  becameReady,
  cropPictures,
  pdfLibCropper,
  pdfLibRenderer,
  pdfRect,
  pictureOf,
  picturePath,
  wantedPictures,
} = require('./pictures.js');

const UID = 'u1';
const SHEET = 'sheet-1';
const MATERIAL = `users/${UID}/jp_materials/${SHEET}`;
const FOLDER = `users/${UID}/sheets/${SHEET}/`;
const LEAN = `${FOLDER}lean.json`;
const PICTURES = `${FOLDER}pictures/`;
const NOW = new Date('2026-12-20T10:00:00Z');
const USAGE = `users/${UID}/jp_usage/2026-12`;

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
    doc(p) {
      return {
        path: p,
        get: async () => snap(p),
        update: async (data) => apply(p, data, false),
      };
    },
    async runTransaction(fn) {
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
        async download() {
          downloads.push(name);
          if (!store.has(name)) throw new Error(`NOT_FOUND: ${name}`);
          return [store.get(name).bytes];
        },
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

// A fake PDF: its bytes name its page count, "%PDF pages=2".
function pdfFile(pages, tag = '') {
  return { bytes: Buffer.from(`%PDF pages=${pages}${tag}`), contentType: 'application/pdf' };
}

function jpgFile(tag) {
  return { bytes: Buffer.from(`JPG ${tag}`), contentType: 'image/jpeg' };
}

function leanFile(doc) {
  return { bytes: Buffer.from(JSON.stringify(doc)), contentType: 'application/json' };
}

// The renderer names each page it renders by its file's bytes and its place in the file.
function fakeRenderer({ failOn } = {}) {
  return {
    renders: [],
    async pageCount(bytes) {
      return Number(/pages=(\d+)/.exec(Buffer.from(bytes).toString())[1]);
    },
    async render({ bytes, type, index }) {
      const name = `${Buffer.from(bytes).toString()}#${index}`;
      this.renders.push(name);
      if (failOn && failOn(name)) throw new Error('cannot render');
      return { name, type };
    },
  };
}

// The cropper writes the page it was given and the box into the crop's bytes.
function fakeCropper({ onCrop } = {}) {
  return {
    crops: [],
    async crop(page, box) {
      this.crops.push({ page: page.name, box });
      if (onCrop) await onCrop(this.crops.length);
      return {
        bytes: Buffer.from(JSON.stringify({ page: page.name, box })),
        contentType: 'image/png',
        ext: 'png',
      };
    },
  };
}

function item(surface, picture) {
  const it = { kind: 'word', surface, kana: 'みず', en: surface };
  if (picture) it.picture = picture;
  return it;
}

const BOX_A = [0.1, 0.2, 0.4, 0.5];
const BOX_B = [0.5, 0.5, 0.9, 0.95];
const BOX_C = [0, 0, 1, 0.25];

// One sheet record: a picture on page 1 (the JPEG), two on page 3 (the PDF's second page),
// and one item with no picture.
const DOC = {
  sheets: [{
    id: SHEET,
    title: 'Drinks',
    items: [
      item('water', { page: 1, box: BOX_A }),
      item('tea'),
      item('coffee', { page: 3, box: BOX_B }),
      item('milk', { page: 3, box: BOX_C }),
    ],
    examples: [],
    patterns: [],
    tables: [],
  }],
};

function setup({ material = { kind: 'sheet', status: 'ready' }, usage, doc = DOC, files,
  renderer, cropper, maxCrops, cfg } = {}) {
  const initial = {};
  if (material) initial[MATERIAL] = material;
  if (usage !== undefined) initial[USAGE] = usage;
  const db = fakeDb(initial);
  const bucket = fakeBucket(files || {
    [`${FOLDER}page-1.jpg`]: jpgFile('one'),
    [`${FOLDER}page-2.pdf`]: pdfFile(2),
    ...(doc ? { [LEAN]: leanFile(doc) } : {}),
  });
  const deps = {
    db,
    bucket,
    renderer: renderer || fakeRenderer(),
    cropper: cropper || fakeCropper(),
    now: () => NOW,
    ...(maxCrops ? { maxCrops } : {}),
    ...(cfg ? { config: cfg } : {}),
  };
  return { db, bucket, deps, run: () => cropPictures({ uid: UID, sheetId: SHEET }, deps) };
}

function cached(bucket) {
  return [...bucket.store.keys()].filter((n) => n.startsWith(PICTURES)).sort();
}

function cropOf(bucket, name) {
  return JSON.parse(bucket.store.get(name).bytes.toString());
}

// ---- cropping and caching ------------------------------------------------

test('a ready sheet crops each kept picture from its page and caches it per item', async () => {
  const { db, bucket, deps, run } = setup();
  const result = await run();

  assert.deepEqual(result, { status: 'done', cropped: 3, failed: 0, skipped: 0 });
  // One file per item with a picture, named by its record and its place in the items.
  assert.deepEqual(cached(bucket), [
    `${PICTURES}${SHEET}/0.png`,
    `${PICTURES}${SHEET}/2.png`,
    `${PICTURES}${SHEET}/3.png`,
  ]);
  assert.equal(picturePath(UID, SHEET, SHEET, 2, 'png'), `${PICTURES}${SHEET}/2.png`);
  // Pages are numbered as the extraction reads them: the picture is page 1, the PDF's
  // pages are 2 and 3, so page 3 is the PDF's second page (index 1).
  assert.deepEqual(cropOf(bucket, `${PICTURES}${SHEET}/0.png`), { page: 'JPG one#0', box: BOX_A });
  assert.deepEqual(cropOf(bucket, `${PICTURES}${SHEET}/2.png`), { page: '%PDF pages=2#1', box: BOX_B });
  assert.deepEqual(cropOf(bucket, `${PICTURES}${SHEET}/3.png`), { page: '%PDF pages=2#1', box: BOX_C });
  assert.equal(bucket.store.get(`${PICTURES}${SHEET}/0.png`).contentType, 'image/png');
  // Two pictures on one page render that page once.
  assert.deepEqual(deps.renderer.renders, ['JPG one#0', '%PDF pages=2#1']);

  const material = db.docs.get(MATERIAL);
  assert.equal(material.pictureCount, 3);
  assert.deepEqual(material.picturesDoneAt, NOW);
  assert.deepEqual(material.picturesStartedAt, NOW);
  // The material's status stays as the app wrote it.
  assert.equal(material.status, 'ready');
});

test('each crop adds 1 to the usage count, beside the extraction count', async () => {
  const { db, run } = setup({ usage: { extractions: 4, crops: 2 } });
  await run();
  assert.deepEqual(db.docs.get(USAGE), { extractions: 4, crops: 5 });
});

test('the first crop of the month starts the usage count', async () => {
  const { db, run } = setup();
  await run();
  assert.deepEqual(db.docs.get(USAGE), { crops: 3 });
});

test('an item with no picture gets no file, so it keeps its text tries', async () => {
  const doc = {
    sheets: [{
      id: SHEET,
      title: 'Drinks',
      items: [
        item('tea'),
        item('juice', { page: 1, box: [0.5, 0.1, 0.2, 0.3] }), // left after right
        item('soda', { page: 0, box: BOX_A }), // no page 0
        item('beer', { page: 1, box: [0, 0, 1.5, 1] }), // past the page
        item('sake', { page: 1 }), // no box
      ],
    }],
  };
  const { db, bucket, deps, run } = setup({ doc });
  const result = await run();
  assert.deepEqual(result, { status: 'done', cropped: 0, failed: 0, skipped: 0 });
  assert.deepEqual(cached(bucket), []);
  assert.equal(deps.cropper.crops.length, 0);
  assert.equal(db.docs.get(USAGE), undefined);
  assert.equal(db.docs.get(MATERIAL).pictureCount, 0);
  // No page is read when no item needs one.
  assert.deepEqual(bucket.downloads, [LEAN]);
});

test('only kept items crop: the records the app wrote at Looks right', async () => {
  // The learner removed "water" at review, so the kept records hold only the PDF items.
  const doc = structuredClone(DOC);
  doc.sheets[0].items.splice(0, 1);
  const { bucket, run } = setup({ doc });
  await run();
  assert.deepEqual(cached(bucket), [`${PICTURES}${SHEET}/1.png`, `${PICTURES}${SHEET}/2.png`]);
  // The picture page 1 holds no kept picture, but its place still counts, so page 3 is the
  // PDF's second page.
  assert.deepEqual(cropOf(bucket, `${PICTURES}${SHEET}/1.png`).page, '%PDF pages=2#1');
});

test('a lean file with more sheet records caches under each record id', async () => {
  const doc = {
    sheets: [
      { id: `${SHEET}-1`, title: 'One', items: [item('water', { page: 1, box: BOX_A })] },
      { id: `${SHEET}-2`, title: 'Two', items: [item('tea'), item('milk', { page: 2, box: BOX_B })] },
    ],
  };
  const { bucket, run } = setup({ doc });
  await run();
  assert.deepEqual(cached(bucket), [
    `${PICTURES}${SHEET}-1/0.png`,
    `${PICTURES}${SHEET}-2/1.png`,
  ]);
  assert.equal(cropOf(bucket, `${PICTURES}${SHEET}-2/1.png`).page, '%PDF pages=2#0');
});

// ---- when it runs --------------------------------------------------------

test('the move into ready starts the crops, and no other change does', () => {
  assert.equal(becameReady({ kind: 'sheet', status: 'review' }, { kind: 'sheet', status: 'ready' }), true);
  assert.equal(becameReady(undefined, { kind: 'sheet', status: 'ready' }), true);
  // A later change to a ready sheet, such as its goal links, is not a new start.
  assert.equal(becameReady({ kind: 'sheet', status: 'ready' },
    { kind: 'sheet', status: 'ready', goalIds: ['g1'] }), false);
  assert.equal(becameReady({ kind: 'sheet', status: 'extracting' }, { kind: 'sheet', status: 'review' }), false);
  assert.equal(becameReady({ kind: 'course' }, { kind: 'course', status: 'ready' }), false);
  assert.equal(becameReady({ kind: 'sheet', status: 'ready' }, undefined), false);
});

test('a sheet that is not ready crops nothing and counts nothing', async () => {
  for (const material of [
    { kind: 'sheet', status: 'review' },
    { kind: 'sheet', status: 'failed' },
    { kind: 'course', status: 'ready' },
    null,
  ]) {
    const { db, bucket, deps, run } = setup({ material });
    assert.deepEqual(await run(), { status: 'skipped' });
    assert.deepEqual(cached(bucket), []);
    assert.equal(deps.cropper.crops.length, 0);
    assert.equal(db.docs.get(USAGE), undefined);
  }
});

test('a second delivery of the trigger neither crops nor counts twice', async () => {
  const { db, bucket, deps, run } = setup();
  await run();
  const again = await run();
  assert.deepEqual(again, { status: 'skipped' });
  assert.equal(deps.cropper.crops.length, 3);
  assert.equal(cached(bucket).length, 3);
  assert.deepEqual(db.docs.get(USAGE), { crops: 3 });
});

// ---- limits and failures -------------------------------------------------

test('no page past the page cap is read, and its pictures keep their text tries', async () => {
  const doc = {
    sheets: [{
      id: SHEET,
      title: 'Long',
      items: [
        item('water', { page: 2, box: BOX_A }),
        item('tea', { page: config.PAGE_CAP + 1, box: BOX_B }),
      ],
    }],
  };
  const files = {
    [`${FOLDER}page-1.pdf`]: pdfFile(config.PAGE_CAP + 2),
    [`${FOLDER}page-2.jpg`]: jpgFile('late'),
    [LEAN]: leanFile(doc),
  };
  const { db, bucket, deps, run } = setup({ doc, files });
  const result = await run();
  assert.deepEqual(result, { status: 'done', cropped: 1, failed: 0, skipped: 0 });
  assert.deepEqual(cached(bucket), [`${PICTURES}${SHEET}/0.png`]);
  assert.deepEqual(deps.renderer.renders, [`%PDF pages=${config.PAGE_CAP + 2}#1`]);
  // The page past the cap is in a file the run never downloads.
  assert.ok(!bucket.downloads.includes(`${FOLDER}page-2.jpg`));
  assert.deepEqual(db.docs.get(USAGE), { crops: 1 });
});

test('a page that cannot be rendered leaves its items their text tries and counts nothing for them', async () => {
  const renderer = fakeRenderer({ failOn: (name) => name.startsWith('JPG') });
  const { db, bucket, run } = setup({ renderer });
  const result = await run();
  assert.deepEqual(result, { status: 'done', cropped: 2, failed: 1, skipped: 0 });
  assert.deepEqual(cached(bucket), [`${PICTURES}${SHEET}/2.png`, `${PICTURES}${SHEET}/3.png`]);
  assert.deepEqual(db.docs.get(USAGE), { crops: 2 });
});

test('a picture on a page the upload does not hold is a failed crop, not a count', async () => {
  const doc = { sheets: [{ id: SHEET, title: 'x', items: [item('water', { page: 4, box: BOX_A })] }] };
  const { db, bucket, run } = setup({ doc });
  const result = await run();
  assert.deepEqual(result, { status: 'done', cropped: 0, failed: 1, skipped: 0 });
  assert.deepEqual(cached(bucket), []);
  assert.equal(db.docs.get(USAGE), undefined);
});

test('a page file over the size limit is never downloaded', async () => {
  const files = {
    [`${FOLDER}page-1.jpg`]: { ...jpgFile('big'), size: config.MAX_PAGE_BYTES + 1 },
    [`${FOLDER}page-2.pdf`]: pdfFile(2),
    [LEAN]: leanFile(DOC),
  };
  const { db, bucket, run } = setup({ files });
  const result = await run();
  assert.equal(result.cropped, 0);
  assert.equal(result.failed, 3);
  assert.deepEqual(bucket.downloads, [LEAN]);
  assert.equal(db.docs.get(USAGE), undefined);
});

// ---- the page sources ------------------------------------------------------

/** A lean file with one picture item on each of [pages], and the given lists. */
function sourced(pages, { unread, sources }) {
  return {
    sheets: [{ id: SHEET, title: 'x', items: pages.map((page) => item(`w${page}`, { page, box: BOX_A })) }],
    ...(unread ? { unread } : {}),
    pages: sources,
  };
}

test('a bad page 1 before a good page 2: page 2 crops from its own file, page 1 is not downloaded', async () => {
  const doc = sourced([1, 2], {
    unread: [{ page: 1, reason: 'damaged', source: 'pdf' }],
    sources: [
      { page: 1, file: 'page-1.pdf', place: 1 },
      { page: 2, file: 'page-2.pdf', place: 1 },
    ],
  });
  const { bucket, run } = setup({
    doc,
    files: {
      // The bad file says it has 3 pages, so a walk would place page 2 inside it.
      [`${FOLDER}page-1.pdf`]: pdfFile(3),
      [`${FOLDER}page-2.pdf`]: pdfFile(1, ' good'),
      [LEAN]: leanFile(doc),
    },
  });
  assert.deepEqual(await run(), { status: 'done', cropped: 1, failed: 1, skipped: 0 });
  assert.equal(cropOf(bucket, `${PICTURES}${SHEET}/1.png`).page, '%PDF pages=1 good#0');
  assert.ok(!bucket.downloads.includes(`${FOLDER}page-1.pdf`));
});

test('a retake is used only when the page sources name it inside retakes/', async () => {
  const files = (doc) => ({
    [`${FOLDER}page-1.jpg`]: jpgFile('first'),
    [`${FOLDER}page-2.pdf`]: pdfFile(2),
    [`${FOLDER}retakes/new.jpg`]: jpgFile('retake'),
    [`${FOLDER}retakes/newer.jpg`]: jpgFile('later'),
    [LEAN]: leanFile(doc),
  });
  const named = sourced([1, 3], {
    sources: [
      { page: 1, file: 'retakes/new.jpg', place: 1 },
      { page: 2, file: 'page-2.pdf', place: 1 },
      { page: 3, file: 'page-2.pdf', place: 2 },
    ],
  });
  const used = setup({ doc: named, files: files(named) });
  assert.equal((await used.run()).cropped, 2);
  assert.equal(cropOf(used.bucket, `${PICTURES}${SHEET}/0.png`).page, 'JPG retake#0');
  assert.equal(cropOf(used.bucket, `${PICTURES}${SHEET}/1.png`).page, '%PDF pages=2#1');
  assert.ok(!used.bucket.downloads.includes(`${FOLDER}retakes/newer.jpg`));

  const plain = sourced([1], { sources: [{ page: 1, file: 'page-1.jpg', place: 1 }] });
  const unused = setup({ doc: plain, files: files(plain) });
  assert.equal((await unused.run()).cropped, 1);
  assert.equal(cropOf(unused.bucket, `${PICTURES}${SHEET}/0.png`).page, 'JPG first#0');
});

test('two sources that name one page download only the first retake', async () => {
  const doc = sourced([1], {
    sources: [
      { page: 1, file: 'retakes/a.jpg', place: 1 },
      { page: 1, file: 'retakes/b.jpg', place: 1 },
    ],
  });
  const { bucket, run } = setup({
    doc,
    files: {
      [`${FOLDER}retakes/a.jpg`]: jpgFile('a'),
      [`${FOLDER}retakes/b.jpg`]: jpgFile('b'),
      [LEAN]: leanFile(doc),
    },
  });
  assert.deepEqual(await run(), { status: 'done', cropped: 1, failed: 0, skipped: 0 });
  assert.deepEqual(bucket.downloads, [LEAN, `${FOLDER}retakes/a.jpg`]);
  assert.equal(cropOf(bucket, `${PICTURES}${SHEET}/0.png`).page, 'JPG a#0');
});

test('a page source that is no page file of this sheet crops nothing', async () => {
  for (const file of ['../sheet-2/page-1.jpg', 'retakes/../page-1.jpg', 'retakes/a/b.jpg',
    'voices/1.jpg', 'retakes/', 'gone.jpg']) {
    const doc = sourced([1], { sources: [{ page: 1, file, place: 1 }] });
    const { bucket, run } = setup({
      doc,
      files: {
        [`${FOLDER}page-1.jpg`]: jpgFile('one'),
        [`${FOLDER}voices/1.jpg`]: jpgFile('voice'),
        [`${FOLDER}retakes/a/b.jpg`]: jpgFile('deep'),
        [`users/${UID}/sheets/sheet-2/page-1.jpg`]: jpgFile('other'),
        [LEAN]: leanFile(doc),
      },
    });
    assert.deepEqual(await run(), { status: 'done', cropped: 0, failed: 1, skipped: 0 }, file);
    assert.deepEqual(bucket.downloads, [LEAN], file);
  }
});

test('with page sources, a file that is too large or does not open costs only its own pages', async () => {
  const doc = sourced([1, 2, 3], {
    sources: [
      { page: 1, file: 'page-1.jpg', place: 1 },
      { page: 2, file: 'page-2.pdf', place: 1 },
      { page: 3, file: 'page-3.jpg', place: 1 },
    ],
  });
  const { bucket, run } = setup({
    doc,
    files: {
      [`${FOLDER}page-1.jpg`]: { ...jpgFile('big'), size: config.MAX_PAGE_BYTES + 1 },
      [`${FOLDER}page-2.pdf`]: { bytes: Buffer.from('broken'), contentType: 'application/pdf' },
      [`${FOLDER}page-3.jpg`]: jpgFile('three'),
      [LEAN]: leanFile(doc),
    },
  });
  assert.deepEqual(await run(), { status: 'done', cropped: 1, failed: 2, skipped: 0 });
  assert.equal(cropOf(bucket, `${PICTURES}${SHEET}/2.png`).page, 'JPG three#0');
  assert.ok(!bucket.downloads.includes(`${FOLDER}page-1.jpg`));
});

test('a sheet crops at most the crop cap, and the rest keep their text tries', async () => {
  const items = Array.from({ length: 5 }, (_, i) => item(`w${i}`, { page: 1, box: BOX_A }));
  const doc = { sheets: [{ id: SHEET, title: 'Many', items }] };
  const { db, bucket, run } = setup({ doc, maxCrops: 3 });
  const result = await run();
  assert.deepEqual(result, { status: 'done', cropped: 3, failed: 0, skipped: 2 });
  assert.equal(cached(bucket).length, 3);
  assert.deepEqual(db.docs.get(USAGE), { crops: 3 });
  assert.ok(MAX_CROPS_PER_SHEET >= 1);
});

test('a missing or unreadable lean file crops nothing and still marks the run done', async () => {
  const { db, bucket, run } = setup({ doc: null });
  assert.deepEqual(await run(), { status: 'done', cropped: 0, failed: 0, skipped: 0 });
  assert.deepEqual(cached(bucket), []);
  assert.equal(db.docs.get(MATERIAL).pictureCount, 0);
});

test('a sheet deleted during the run stops the count and leaves no crop behind', async () => {
  let db;
  const cropper = fakeCropper({
    onCrop: async (n) => {
      if (n === 2) db.docs.delete(MATERIAL);
    },
  });
  const setupResult = setup({ cropper });
  db = setupResult.db;
  const result = await setupResult.run();
  assert.deepEqual(result, { status: 'gone' });
  assert.deepEqual(cached(setupResult.bucket), []);
  // The first crop counted, the second found the material gone and counted nothing.
  assert.deepEqual(db.docs.get(USAGE), { crops: 1 });
  assert.equal(cropper.crops.length, 2);
});

// Replaces the material's update with [update], which gets the docs map and the data.
function failFinalUpdate(db, update) {
  const doc = db.doc.bind(db);
  db.doc = (p) => {
    const ref = doc(p);
    if (p !== MATERIAL) return ref;
    return { ...ref, update: async (data) => update(db.docs, data) };
  };
}

test('a failed final update keeps the counted crops while the material still exists', async () => {
  const { db, bucket, run } = setup();
  const unavailable = Object.assign(new Error('UNAVAILABLE: try again'), { code: 14 });
  failFinalUpdate(db, async () => {
    throw unavailable;
  });
  await assert.rejects(run(), (err) => err === unavailable);
  // The three crops counted on jp_usage stay cached for the learner.
  assert.deepEqual(cached(bucket), [
    picturePath(UID, SHEET, SHEET, 0, 'png'),
    picturePath(UID, SHEET, SHEET, 2, 'png'),
    picturePath(UID, SHEET, SHEET, 3, 'png'),
  ]);
  assert.deepEqual(bucket.deletes, []);
  assert.deepEqual(db.docs.get(USAGE), { crops: 3 });
  assert.ok(db.docs.has(MATERIAL));
  assert.equal(db.docs.get(MATERIAL).picturesDoneAt, undefined);
});

test('a final update that fails because the material is gone leaves no crop behind', async () => {
  const { db, bucket, run } = setup();
  failFinalUpdate(db, async (docs) => {
    // The learner deletes the sheet after the last crop counted.
    docs.delete(MATERIAL);
    throw new Error(`NOT_FOUND: ${MATERIAL}`);
  });
  assert.deepEqual(await run(), { status: 'gone' });
  assert.deepEqual(cached(bucket), []);
  assert.deepEqual(db.docs.get(USAGE), { crops: 3 });
});

// ---- the picture place ---------------------------------------------------

test('pictureOf reads only a whole {page, box} in the shape lean.py checks', () => {
  assert.deepEqual(pictureOf(item('a', { page: 2, box: BOX_A })), { page: 2, box: BOX_A });
  assert.equal(pictureOf(item('a')), null);
  assert.equal(pictureOf(item('a', { page: 1.5, box: BOX_A })), null);
  assert.equal(pictureOf(item('a', { page: 1, box: [0, 0, 1] })), null);
  assert.equal(pictureOf(item('a', { page: 1, box: [0, 0.5, 1, 0.5] })), null);
  assert.equal(pictureOf(item('a', { page: 1, box: [0, '0', 1, 1] })), null);
  assert.equal(pictureOf(null), null);
});

test('a record with no usable id is skipped, so no path is built from bad text', () => {
  const doc = {
    sheets: [
      { title: 'no id', items: [item('a', { page: 1, box: BOX_A })] },
      { id: '', title: 'empty', items: [item('a', { page: 1, box: BOX_A })] },
      { id: 7, title: 'number', items: [item('a', { page: 1, box: BOX_A })] },
      { id: '../x', title: 'slash', items: [item('a', { page: 1, box: BOX_A })] },
      { id: '..', title: 'up', items: [item('a', { page: 1, box: BOX_A })] },
      { id: '.', title: 'here', items: [item('a', { page: 1, box: BOX_A })] },
      { id: 'a\\b', title: 'backslash', items: [item('a', { page: 1, box: BOX_A })] },
      { id: SHEET, title: 'ok', items: [item('a', { page: 1, box: BOX_A })] },
      // Dots inside an id are not a path step, so this record is kept.
      { id: 'a..b', title: 'inner dots', items: [item('a', { page: 1, box: BOX_A })] },
    ],
  };
  assert.deepEqual(wantedPictures(doc), [
    { recordId: SHEET, index: 0, page: 1, box: BOX_A },
    { recordId: 'a..b', index: 0, page: 1, box: BOX_A },
  ]);
  assert.deepEqual(wantedPictures(null), []);
});

// ---- the real clients, on a fake pdf-lib ---------------------------------

test('pdfRect maps a box on the page as it shows to PDF points, for each rotation', () => {
  const base = { x: 0, y: 0, width: 600, height: 800 };
  const box = [0.1, 0.2, 0.5, 0.25];
  // No rotation: y runs up from the bottom.
  assert.deepEqual(pdfRect(box, base, 0), { x: 60, y: 600, width: 240, height: 40 });
  // 90: the page shows 800 wide and 600 high. Its left edge is the PDF's bottom edge.
  assert.deepEqual(pdfRect(box, base, 90), { x: 120, y: 80, width: 30, height: 320 });
  assert.deepEqual(pdfRect(box, base, 180), { x: 300, y: 160, width: 240, height: 40 });
  assert.deepEqual(pdfRect(box, base, 270), { x: 450, y: 400, width: 30, height: 320 });
  assert.deepEqual(pdfRect(box, base, -90), pdfRect(box, base, 270));
  // A crop box that does not start at 0 shifts the rectangle.
  assert.deepEqual(pdfRect([0, 0, 1, 1], { x: 10, y: 20, width: 100, height: 200 }, 0),
    { x: 10, y: 20, width: 100, height: 200 });
});

function fakePdfLib() {
  const calls = [];
  const page = {
    getCropBox: () => ({ x: 0, y: 0, width: 600, height: 800 }),
    getRotation: () => ({ angle: 0 }),
    setMediaBox: (...a) => calls.push(['media', ...a]),
    setCropBox: (...a) => calls.push(['crop', ...a]),
    drawImage: (img, opts) => calls.push(['draw', img.kind, opts.width, opts.height]),
  };
  const doc = (tag) => ({
    getPageCount: () => 3,
    getPage: () => page,
    copyPages: async (src, idx) => {
      calls.push(['copy', src.tag, ...idx]);
      return [page];
    },
    addPage: (size) => {
      calls.push(['add', ...(Array.isArray(size) ? size : [])]);
      return page;
    },
    embedJpg: async () => ({ kind: 'jpg', width: 300, height: 200 }),
    embedPng: async () => ({ kind: 'png', width: 30, height: 20 }),
    save: async () => Buffer.from('%PDF out'),
    tag,
  });
  return {
    calls,
    lib: {
      PDFDocument: {
        load: async (bytes) => doc(Buffer.from(bytes).toString()),
        create: async () => doc('new'),
      },
    },
  };
}

test('the pdf-lib renderer copies one PDF page, and makes a picture a page of its own size', async () => {
  const fake = fakePdfLib();
  const renderer = pdfLibRenderer(() => fake.lib);
  assert.equal(await renderer.pageCount(Buffer.from('%PDF')), 3);

  const pdfPage = await renderer.render({ bytes: Buffer.from('%PDF src'), type: 'application/pdf', index: 2 });
  assert.equal(Buffer.from(pdfPage.pdf).toString(), '%PDF out');
  assert.deepEqual(fake.calls.slice(0, 2), [['copy', '%PDF src', 2], ['add']]);

  fake.calls.length = 0;
  await renderer.render({ bytes: Buffer.from('jpg'), type: 'image/jpeg', index: 0 });
  assert.deepEqual(fake.calls, [['add', 300, 200], ['draw', 'jpg', 300, 200]]);

  await assert.rejects(renderer.render({ bytes: Buffer.from('w'), type: 'image/webp', index: 0 }));
});

test('the pdf-lib cropper sets the page to the picture box and returns a PDF', async () => {
  const fake = fakePdfLib();
  const cropper = pdfLibCropper(() => fake.lib);
  const crop = await cropper.crop({ pdf: Buffer.from('%PDF page') }, [0.1, 0.2, 0.5, 0.25]);
  assert.deepEqual(crop.contentType, 'application/pdf');
  assert.equal(crop.ext, 'pdf');
  assert.equal(crop.bytes.toString(), '%PDF out');
  assert.deepEqual(fake.calls, [['media', 60, 600, 240, 40], ['crop', 60, 600, 240, 40]]);
});

test('the module loads with no npm package, and its triggers stay out of its plain exports', () => {
  const mod = require('./pictures.js');
  assert.ok(!Object.keys(mod).includes('triggers'));
  assert.ok(Object.getOwnPropertyDescriptor(mod, 'triggers').get);
});
