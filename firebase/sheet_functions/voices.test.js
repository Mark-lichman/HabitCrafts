// Tests for the role voices (plan 2026-12-16-sheet-upload-and-extraction,
// Task 6, D6, PIN-6, End state 6).
// Run: node --test firebase/sheet_functions/voices.test.js
//
// No network and no npm package (PIN-16): Firestore, Storage and the speech
// service are fakes.
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const {
  MAX_VOICE_LINES,
  ROLE_VOICES,
  SLOW_RATE,
  VOICE_TYPE,
  VoiceError,
  azureVoice,
  becameReady,
  renderVoices,
  roleOf,
  ssml,
  voiceKey,
  voiceLines,
  voicePath,
  voiceText,
} = require('./voices.js');

const UID = 'u1';
const SHEET = 'abcDEF123';
const MATERIAL = `users/${UID}/jp_materials/${SHEET}`;
const FOLDER = `users/${UID}/sheets/${SHEET}/`;
const LEAN = `${FOLDER}lean.json`;
const USAGE = `users/${UID}/jp_usage/2026-12`;
const NOW = new Date('2026-12-20T10:00:00Z');

const DOC = {
  sheets: [{
    id: SHEET,
    title: 'At the shop',
    items: [{ kind: 'word', surface: '水', kana: 'みず', en: 'water' }],
    examples: [
      { text: 'いらっしゃいませ。', en: 'Welcome.', speaker: 'staff' },
      { text: '水{みず}を ください。', en: 'Water, please.', speaker: 'you' },
      { text: '水{みず}を 飲{の}みます。', en: 'I drink water.' },
    ],
    patterns: [],
    tables: [],
  }],
};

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
  const store = new Map(Object.entries(files).map(([k, v]) => [k, {
    bytes: Buffer.from(typeof v === 'string' ? v : JSON.stringify(v)),
    contentType: 'application/json',
  }]));
  const saves = [];
  const deletes = [];
  return {
    store,
    saves,
    deletes,
    file(name) {
      return {
        name,
        async exists() {
          return [store.has(name)];
        },
        async download() {
          if (!store.has(name)) throw Object.assign(new Error(`No such object: ${name}`), { code: 404 });
          return [store.get(name).bytes];
        },
        async save(data, opts) {
          saves.push({ name, opts });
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

function fakeTts(script = []) {
  return {
    calls: [],
    async render(args) {
      this.calls.push(args);
      const next = script.length ? script.shift() : null;
      if (next instanceof Error) throw next;
      return Buffer.from(`mp3 ${args.voice} ${args.slow ? 'slow' : 'normal'} ${args.text}`);
    },
  };
}

function readyMaterial(extra = {}) {
  return { kind: 'sheet', status: 'ready', ...extra };
}

function deps(over = {}) {
  return {
    db: fakeDb({ [MATERIAL]: readyMaterial() }),
    bucket: fakeBucket({ [LEAN]: DOC }),
    tts: fakeTts(),
    now: () => NOW,
    sleep: async () => {},
    ...over,
  };
}

function voiceFiles(bucket) {
  return [...bucket.store.keys()].filter((k) => k.startsWith(`${FOLDER}voices/`)).sort();
}

// ---- the line keys (shared with test/role_audio_test.dart) ----------------

test('a line key reads the sentence as printed, without braces or spaces', () => {
  assert.equal(voiceText('水{みず}を 飲{の}みます。'), '水を飲みます。');
  assert.equal(voiceText(' いらっしゃいませ。 '), 'いらっしゃいませ。');
  assert.equal(voiceKey('水{みず}を 飲{の}みます。'), voiceKey('水を飲みます。'));
  assert.notEqual(voiceKey('水を飲みます。'), voiceKey('水を飲みました。'));
});

test('the line keys match the literals role_audio_test.dart checks, so the app finds each file', () => {
  // The same three literals sit in test/role_audio_test.dart. A change to the key on one
  // side fails both tests until the other side follows.
  assert.equal(voiceKey('いらっしゃいませ。'), '25415ce1a28809c9');
  assert.equal(voiceKey('水{みず}を 飲{の}みます。'), 'af29181b3d80d4bb');
  assert.equal(voiceKey(''), '811c9dc5811c9dc5');
});

test('a line plays in its role voice: staff, you, else the narrator', () => {
  assert.equal(roleOf('staff'), 'staff');
  assert.equal(roleOf('you'), 'you');
  assert.equal(roleOf(undefined), 'narrator');
  assert.equal(roleOf('other'), 'narrator');
  assert.deepEqual(Object.keys(ROLE_VOICES).sort(), ['narrator', 'staff', 'you']);
  for (const v of Object.values(ROLE_VOICES)) assert.match(v, /^ja-JP-\w+Neural$/);
});

test('a voice file sits under the sheet, one per role and line, with a slow copy beside it', () => {
  const key = voiceKey('いらっしゃいませ。');
  assert.equal(voicePath(UID, SHEET, 'staff', 'いらっしゃいませ。', false),
    `${FOLDER}voices/staff-${key}.mp3`);
  assert.equal(voicePath(UID, SHEET, 'staff', 'いらっしゃいませ。', true),
    `${FOLDER}voices/staff-${key}-slow.mp3`);
});

test('voiceLines lists each example line once per role voice, in sheet order', () => {
  const doc = structuredClone(DOC);
  doc.sheets[0].examples.push({ text: 'いらっしゃいませ。', en: 'Welcome.', speaker: 'staff' });
  doc.sheets.push({ id: `${SHEET}-2`, examples: [{ text: 'いらっしゃいませ。', en: 'Hi.' }] });
  const { lines, cut } = voiceLines(doc);
  assert.deepEqual(lines.map((l) => [l.role, l.text]), [
    ['staff', 'いらっしゃいませ。'],
    ['you', '水{みず}を ください。'],
    ['narrator', '水{みず}を 飲{の}みます。'],
    ['narrator', 'いらっしゃいませ。'],
  ]);
  assert.equal(cut, 0);
});

test('voiceLines skips a malformed example and cuts the lines past MAX_VOICE_LINES', () => {
  const examples = [{ en: 'no text' }, { text: '   ', en: 'blank' }, null];
  for (let i = 0; i < MAX_VOICE_LINES + 3; i++) examples.push({ text: `文${i}です。`, en: 'x' });
  const { lines, cut } = voiceLines({ sheets: [{ examples }, 'not a sheet'] });
  assert.equal(lines.length, MAX_VOICE_LINES);
  assert.equal(cut, 3);
  assert.deepEqual(voiceLines(null), { lines: [], cut: 0 });
});

// ---- the speech request ---------------------------------------------------

test('the SSML reads each kanji by its sheet reading, and the slow copy runs at SLOW_RATE', () => {
  const normal = ssml('ja-JP-NanamiNeural', '水{みず}を 飲{の}みます。', false);
  assert.match(normal, /<voice name="ja-JP-NanamiNeural">/);
  assert.match(normal, /<sub alias="みず">水<\/sub>を<sub alias="の">飲<\/sub>みます。/);
  assert.doesNotMatch(normal, /prosody/);
  const slow = ssml('ja-JP-NanamiNeural', 'いらっしゃいませ。', true);
  assert.match(slow, new RegExp(`<prosody rate="${SLOW_RATE}">いらっしゃいませ。</prosody>`));
  assert.match(ssml('v', 'a<b>&"\'', false), /a&lt;b&gt;&amp;&quot;&apos;/);
});

test('the Azure client posts SSML with the key in a header and returns the audio', async () => {
  const posts = [];
  const client = azureVoice({
    key: 'test-key',
    region: 'westus2',
    httpPost: async (url, init) => {
      posts.push({ url, init });
      return { ok: true, status: 200, arrayBuffer: async () => new Uint8Array([1, 2, 3]).buffer };
    },
  });
  const audio = await client.render({ voice: 'ja-JP-KeitaNeural', text: 'はい。', slow: true });
  assert.deepEqual([...audio], [1, 2, 3]);
  assert.equal(posts[0].url, 'https://westus2.tts.speech.microsoft.com/cognitiveservices/v1');
  assert.equal(posts[0].init.method, 'POST');
  assert.equal(posts[0].init.headers['Ocp-Apim-Subscription-Key'], 'test-key');
  assert.equal(posts[0].init.headers['Content-Type'], 'application/ssml+xml');
  assert.match(posts[0].init.headers['X-Microsoft-OutputFormat'], /mp3/);
  assert.equal(posts[0].init.body, ssml('ja-JP-KeitaNeural', 'はい。', true));
});

test('the Azure client maps a failed call to VoiceError and never echoes the key', async () => {
  const cases = [
    [async () => ({ ok: false, status: 401, headers: { get: () => null } }), 'http', null],
    [async () => ({ ok: false, status: 429, headers: { get: () => '7' } }), 'busy', 7],
    [async () => ({ ok: false, status: 429, headers: { get: () => null } }), 'busy', null],
    [async () => { throw new Error('connect failed test-key'); }, 'network', null],
    [async () => ({ ok: true, status: 200, arrayBuffer: async () => new ArrayBuffer(0) }), 'empty', null],
  ];
  for (const [httpPost, code, retryAfter] of cases) {
    const client = azureVoice({ key: 'test-key', region: 'r', httpPost });
    await assert.rejects(client.render({ voice: 'v', text: 't', slow: false }),
      (e) => e instanceof VoiceError && e.code === code && e.retryAfter === retryAfter
        && !e.message.includes('test-key'));
  }
});

// ---- the trigger ----------------------------------------------------------

test('the trigger fires only when a sheet becomes ready', () => {
  assert.equal(becameReady({ kind: 'sheet', status: 'review' }, { kind: 'sheet', status: 'ready' }), true);
  assert.equal(becameReady(undefined, { kind: 'sheet', status: 'ready' }), true);
  assert.equal(becameReady({ kind: 'sheet', status: 'ready' }, { kind: 'sheet', status: 'ready', goalIds: ['g'] }), false);
  assert.equal(becameReady({ kind: 'sheet', status: 'extracting' }, { kind: 'sheet', status: 'review' }), false);
  assert.equal(becameReady({ kind: 'book', status: 'review' }, { kind: 'book', status: 'ready' }), false);
  assert.equal(becameReady({ kind: 'sheet', status: 'review' }, undefined), false);
});

test('the module loads with no npm package and exports its trigger through a getter', () => {
  const mod = require('./voices.js');
  const desc = Object.getOwnPropertyDescriptor(mod, 'triggers');
  assert.ok(desc && typeof desc.get === 'function', 'voices.js exports `triggers` as a getter');
});

// ---- the render -----------------------------------------------------------

test('after Looks right each example line gets its role voice and a slow copy, cached under the sheet', async () => {
  const d = deps();
  const result = await renderVoices({ uid: UID, sheetId: SHEET }, d);
  assert.equal(result.status, 'done');
  assert.deepEqual(result.voices, { rendered: 6, cached: 0, failed: 0, cut: 0 });
  const expected = [];
  for (const [role, text] of [
    ['staff', 'いらっしゃいませ。'],
    ['you', '水{みず}を ください。'],
    ['narrator', '水{みず}を 飲{の}みます。'],
  ]) {
    expected.push(voicePath(UID, SHEET, role, text, false), voicePath(UID, SHEET, role, text, true));
  }
  assert.deepEqual(voiceFiles(d.bucket), expected.sort());
  assert.deepEqual(d.tts.calls.map((c) => [c.voice, c.slow]), [
    [ROLE_VOICES.staff, false], [ROLE_VOICES.staff, true],
    [ROLE_VOICES.you, false], [ROLE_VOICES.you, true],
    [ROLE_VOICES.narrator, false], [ROLE_VOICES.narrator, true],
  ]);
  for (const s of d.bucket.saves) assert.equal(s.opts.contentType, VOICE_TYPE);
  const material = d.db.docs.get(MATERIAL);
  assert.deepEqual(material.voices, { rendered: 6, cached: 0, failed: 0, cut: 0 });
  assert.ok(material.voicesStartedAt && material.voicesDoneAt);
});

test('each render adds 1 to the month usage count, beside the extractions', async () => {
  const d = deps({ db: fakeDb({ [MATERIAL]: readyMaterial(), [USAGE]: { extractions: 2, voices: 4 } }) });
  await renderVoices({ uid: UID, sheetId: SHEET }, d);
  assert.deepEqual(d.db.docs.get(USAGE), { extractions: 2, voices: 10 });
});

test('a cached voice file is never rendered again and adds nothing to the count', async () => {
  const cachedPath = voicePath(UID, SHEET, 'staff', 'いらっしゃいませ。', false);
  const d = deps({ bucket: fakeBucket({ [LEAN]: DOC, [cachedPath]: 'mp3' }) });
  const result = await renderVoices({ uid: UID, sheetId: SHEET }, d);
  assert.deepEqual(result.voices, { rendered: 5, cached: 1, failed: 0, cut: 0 });
  assert.equal(d.tts.calls.length, 5);
  assert.equal(d.db.docs.get(USAGE).voices, 5);
});

test('a sheet that is not ready, not a sheet or gone renders nothing', async () => {
  for (const material of [
    { kind: 'sheet', status: 'review' },
    { kind: 'sheet', status: 'failed' },
    { kind: 'book', status: 'ready' },
    undefined,
  ]) {
    const d = deps({ db: fakeDb(material ? { [MATERIAL]: material } : {}) });
    const result = await renderVoices({ uid: UID, sheetId: SHEET }, d);
    assert.equal(result.status, 'skipped');
    assert.equal(d.tts.calls.length, 0);
    assert.equal(d.db.docs.has(USAGE), false);
  }
});

test('a second delivery of the trigger renders nothing and counts nothing', async () => {
  const d = deps();
  await renderVoices({ uid: UID, sheetId: SHEET }, d);
  const again = await renderVoices({ uid: UID, sheetId: SHEET }, { ...d, tts: fakeTts() });
  assert.equal(again.status, 'skipped');
  assert.equal(d.db.docs.get(USAGE).voices, 6);
});

test('a failed render saves nothing and counts nothing, and the other lines still render', async () => {
  const d = deps({ tts: fakeTts([new VoiceError('http', 'HTTP 500')]) });
  const result = await renderVoices({ uid: UID, sheetId: SHEET }, d);
  assert.equal(result.status, 'done');
  assert.deepEqual(result.voices, { rendered: 5, cached: 0, failed: 1, cut: 0 });
  assert.equal(voiceFiles(d.bucket).includes(voicePath(UID, SHEET, 'staff', 'いらっしゃいませ。', false)), false);
  assert.equal(d.db.docs.get(USAGE).voices, 5);
});

test('a busy service is waited out and the line is tried again', async () => {
  const waits = [];
  const d = deps({
    tts: fakeTts([new VoiceError('busy', 'HTTP 429', 3), new VoiceError('busy', 'HTTP 429', null)]),
    sleep: async (ms) => { waits.push(ms); },
  });
  const result = await renderVoices({ uid: UID, sheetId: SHEET }, d);
  assert.deepEqual(result.voices, { rendered: 6, cached: 0, failed: 0, cut: 0 });
  assert.deepEqual(waits, [3000, 5000]);
  assert.equal(d.db.docs.get(USAGE).voices, 6);
});

test('renders stop at the time budget, and the lines left fall back to device speech', async () => {
  let t = NOW.getTime();
  const d = deps({
    now: () => new Date(t),
    tts: {
      calls: [],
      async render(args) {
        this.calls.push(args);
        t += 60 * 1000;
        return Buffer.from('mp3');
      },
    },
    budgetMs: 150 * 1000,
  });
  const result = await renderVoices({ uid: UID, sheetId: SHEET }, d);
  assert.equal(result.status, 'done');
  assert.equal(result.voices.rendered, 3);
  assert.equal(result.voices.cut, 3);
  assert.equal(d.db.docs.get(USAGE).voices, 3);
});

test('an unreadable lean file renders nothing and marks the voices failed', async () => {
  for (const bucket of [fakeBucket({}), fakeBucket({ [LEAN]: '{not json' })]) {
    const d = deps({ bucket });
    const result = await renderVoices({ uid: UID, sheetId: SHEET }, d);
    assert.equal(result.status, 'failed');
    assert.equal(d.tts.calls.length, 0);
    assert.equal(d.db.docs.get(MATERIAL).voicesFailure, 'no-lean');
  }
});

test('a sheet deleted while its voices render stops, and its voice files are deleted', async () => {
  const d = deps();
  const tts = d.tts;
  const render = tts.render.bind(tts);
  tts.render = async (args) => {
    if (tts.calls.length === 2) d.db.docs.delete(MATERIAL);
    return render(args);
  };
  const result = await renderVoices({ uid: UID, sheetId: SHEET }, d);
  assert.equal(result.status, 'gone');
  assert.deepEqual(voiceFiles(d.bucket), []);
  assert.ok(tts.calls.length <= 3);
});
