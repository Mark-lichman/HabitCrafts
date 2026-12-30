// Tests for the skill sort callable (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1,
// D3, PIN-3, End state 16). Runs with plain `node --test`: the model call is stubbed and
// Firestore is a map, so no npm package loads.
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const config = require('./config.js');
const {
  MAX_FIELD_CHARS, SortError, USAGE_FIELD, checkInput, placeSkills, readSkills, sortSkills,
} = require('./skills.js');

const NOW = new Date(Date.UTC(2026, 11, 27, 9));
const USAGE = 'users/u1/jp_usage/2026-12';

const GOALS = [
  { id: 'k1', canDo: 'Order a drink', keyPhrase: '水をください' },
  { id: 'k2', canDo: 'Ask for the bill', keyPhrase: 'お会計をお願いします' },
];
const ITEMS = [
  { surface: '水', meaning: 'water', kind: 'word' },
  { surface: 'お会計', meaning: 'the bill', kind: 'word' },
  { surface: 'ねこ', meaning: 'cat', kind: 'word' },
];

function fakeDb(initial = {}) {
  const docs = new Map(Object.entries(initial).map(([k, v]) => [k, structuredClone(v)]));
  const snap = (p) => {
    const d = docs.get(p);
    return { exists: d !== undefined, data: () => (d === undefined ? undefined : structuredClone(d)) };
  };
  return {
    docs,
    doc(p) {
      return { path: p };
    },
    async runTransaction(fn) {
      const staged = [];
      const tx = {
        get: async (ref) => snap(ref.path),
        set: (ref, data, opts) => staged.push(() => docs.set(ref.path, opts && opts.merge
          ? { ...(docs.get(ref.path) || {}), ...structuredClone(data) }
          : structuredClone(data))),
      };
      const out = await fn(tx);
      staged.forEach((f) => f());
      return out;
    },
  };
}

/** A model stub that answers [reply] and records each call. */
function fakeModel(reply) {
  const calls = [];
  return {
    calls,
    async complete(args) {
      calls.push(args);
      if (reply instanceof Error) throw reply;
      return { text: typeof reply === 'string' ? reply : JSON.stringify(reply) };
    },
  };
}

const signedIn = (data = { goals: GOALS, items: ITEMS }) => ({
  auth: { uid: 'u1', token: { firebase: { sign_in_provider: 'google.com' } } },
  data,
});

function run(request, { db = fakeDb(), model = fakeModel({ skills: ['k1', 'k2', null] }), cfg = config } = {}) {
  return { db, model, result: sortSkills(request, { db, model, now: () => NOW, cfg }) };
}

const rejectsWith = (code) => (e) => e instanceof SortError && e.code === code;

// ---- the caller check --------------------------------------------------------

test('a caller with no sign-in or an anonymous one is refused before the count', async () => {
  for (const auth of [null, undefined, {}, { uid: '' },
    { uid: 'u1', token: { firebase: { sign_in_provider: 'anonymous' } } }]) {
    const { db, model, result } = run({ auth, data: { goals: GOALS, items: ITEMS } });
    await assert.rejects(result, rejectsWith('unauthenticated'), JSON.stringify(auth));
    assert.equal(db.docs.size, 0);
    assert.equal(model.calls.length, 0);
  }
  const { result } = run(null);
  await assert.rejects(result, rejectsWith('unauthenticated'));
});

test('a signed-in caller gets one goal id or null per item, in item order', async () => {
  const { db, model, result } = run(signedIn());
  assert.deepEqual(await result, { skills: ['k1', 'k2', null] });
  assert.deepEqual(db.docs.get(USAGE), { [USAGE_FIELD]: 1 });
  assert.equal(model.calls.length, 1);
  const call = model.calls[0];
  assert.equal(call.model, config.SKILL_SORT_MODEL);
  assert.equal(call.maxTokens, config.SKILL_SORT_MAX_TOKENS);
  const sent = JSON.parse(call.content);
  assert.deepEqual(sent.goals, GOALS);
  assert.deepEqual(sent.items.map((i) => i.surface), ['水', 'お会計', 'ねこ']);
});

// ---- the item cap ------------------------------------------------------------

test('more items than the cap are refused before the count and the model call', async () => {
  const many = Array.from({ length: config.MAX_SORT_ITEMS + 1 }, (_, n) => ({
    surface: `w${n}`, meaning: '', kind: 'word',
  }));
  const { db, model, result } = run(signedIn({ goals: GOALS, items: many }));
  await assert.rejects(result, rejectsWith('invalid-argument'));
  assert.equal(db.docs.size, 0);
  assert.equal(model.calls.length, 0);

  // At the cap itself the sort runs.
  const atCap = many.slice(0, config.MAX_SORT_ITEMS);
  const ok = run(signedIn({ goals: GOALS, items: atCap }), { model: fakeModel({ skills: [] }) });
  assert.equal((await ok.result).skills.length, config.MAX_SORT_ITEMS);
});

test('a request of the wrong shape is refused before the count', async () => {
  const bad = [
    null,
    'goals',
    {},
    { goals: [], items: ITEMS },
    { goals: GOALS, items: [] },
    { goals: GOALS, items: [{ surface: 7 }] },
    { goals: GOALS, items: [ITEMS[0], null] },
    { goals: GOALS, items: [ITEMS[0], 'ねこ'] },
    { goals: GOALS, items: [ITEMS[0], { meaning: 'cat', kind: 'word' }] },
    { goals: GOALS, items: [ITEMS[0], { surface: 'ねこ', meaning: 7 }] },
    { goals: GOALS, items: [ITEMS[0], { surface: 'ねこ', kind: ['word'] }] },
    { goals: [{ id: 'k1', canDo: 3 }], items: ITEMS },
    { goals: [{ id: ' ', canDo: 'x' }], items: ITEMS },
    { goals: [{ id: 'k1', canDo: 'x'.repeat(MAX_FIELD_CHARS + 1) }], items: ITEMS },
    { goals: [GOALS[0], GOALS[0]], items: ITEMS },
    { goals: Array.from({ length: config.MAX_SORT_GOALS + 1 }, (_, n) => ({ id: `g${n}`, canDo: 'x' })), items: ITEMS },
  ];
  for (const data of bad) {
    const { db, model, result } = run(signedIn(data));
    await assert.rejects(result, rejectsWith('invalid-argument'), JSON.stringify(data)?.slice(0, 80));
    assert.equal(db.docs.size, 0);
    assert.equal(model.calls.length, 0);
  }
});

// ---- an item the sort cannot read --------------------------------------------

// Each row is one item the sort cannot read. The expected replies below are written out by
// hand, never computed by skills.js.
const OVER = 'x'.repeat(MAX_FIELD_CHARS + 1);
const UNREADABLE = {
  'an empty surface': { surface: '', meaning: 'an untitled table', kind: 'table' },
  'a surface of spaces': { surface: ' 　\n', meaning: '', kind: 'table' },
  'a surface over the field cap': { surface: OVER, meaning: '', kind: 'sentence' },
  'a meaning over the field cap': { surface: '長い', meaning: OVER, kind: 'sentence' },
  'a kind over the field cap': { surface: '長い', meaning: 'long', kind: OVER },
};

test('one item the sort cannot read costs that item, and the others still sort', async () => {
  for (const [name, item] of Object.entries(UNREADABLE)) {
    // The model answers the items it was sent, in order: 水, お会計, ねこ.
    const places = {
      first: { items: [item, ...ITEMS], want: [null, 'k1', 'k2', 'k1'] },
      middle: { items: [ITEMS[0], item, ITEMS[1], ITEMS[2]], want: ['k1', null, 'k2', 'k1'] },
      last: { items: [...ITEMS, item], want: ['k1', 'k2', 'k1', null] },
      'first and last': { items: [item, ...ITEMS, item], want: [null, 'k1', 'k2', 'k1', null] },
    };
    for (const [place, { items, want }] of Object.entries(places)) {
      const { db, model, result } = run(signedIn({ goals: GOALS, items }),
        { model: fakeModel({ skills: ['k1', 'k2', 'k1'] }) });
      assert.deepEqual(await result, { skills: want }, `${name}, ${place}`);
      assert.deepEqual(db.docs.get(USAGE), { [USAGE_FIELD]: 1 }, `${name}, ${place}`);
      // The model reads the other items only, numbered from 0, and never the unreadable one.
      const sent = JSON.parse(model.calls[0].content).items;
      assert.deepEqual(sent, [
        { n: 0, surface: '水', meaning: 'water', kind: 'word' },
        { n: 1, surface: 'お会計', meaning: 'the bill', kind: 'word' },
        { n: 2, surface: 'ねこ', meaning: 'cat', kind: 'word' },
      ], `${name}, ${place}`);
    }
  }
});

test('a field at the cap itself is read', async () => {
  const atCap = 'x'.repeat(MAX_FIELD_CHARS);
  const items = [{ surface: atCap, meaning: atCap, kind: atCap }, ITEMS[0]];
  const { model, result } = run(signedIn({ goals: GOALS, items }), { model: fakeModel({ skills: ['k2', 'k1'] }) });
  assert.deepEqual(await result, { skills: ['k2', 'k1'] });
  assert.equal(JSON.parse(model.calls[0].content).items[0].surface, atCap);
});

test('a request with no item the sort can read gets all nulls, with no count and no model call', async () => {
  for (const [name, item] of Object.entries(UNREADABLE)) {
    for (const items of [[item], [item, item]]) {
      const { db, model, result } = run(signedIn({ goals: GOALS, items }));
      assert.deepEqual(await result, { skills: items.map(() => null) }, name);
      assert.equal(db.docs.size, 0, name);
      assert.equal(model.calls.length, 0, name);
    }
  }
});

// ---- the character budget ----------------------------------------------------

// The ITEMS field lengths, summed by hand: 水 water word is 10, お会計 the bill word is 15,
// ねこ cat word is 9.
const SENT = [
  { n: 0, surface: '水', meaning: 'water', kind: 'word' },
  { n: 1, surface: 'お会計', meaning: 'the bill', kind: 'word' },
  { n: 2, surface: 'ねこ', meaning: 'cat', kind: 'word' },
];

test('items past the character budget get null, are not sent, and the items inside it sort', async () => {
  const rows = {
    // The first two fill the budget exactly, so the third is past it.
    'a budget of 25': { budget: 25, items: ITEMS, want: ['k1', 'k2', null], sent: SENT.slice(0, 2) },
    // The second does not fit, so the third is past the budget though it alone would fit.
    'a budget of 24': { budget: 24, items: ITEMS, want: ['k1', null, null], sent: SENT.slice(0, 1) },
    // An item the sort cannot read spends none of the budget.
    'an unreadable item first': {
      budget: 25, items: [UNREADABLE['a meaning over the field cap'], ...ITEMS],
      want: [null, 'k1', 'k2', null], sent: SENT.slice(0, 2),
    },
    'a budget all items fit': { budget: 34, items: ITEMS, want: ['k1', 'k2', 'k1'], sent: SENT },
  };
  for (const [name, { budget, items, want, sent }] of Object.entries(rows)) {
    const { db, model, result } = run(signedIn({ goals: GOALS, items }), {
      cfg: { ...config, MAX_SORT_CHARS: budget },
      model: fakeModel({ skills: ['k1', 'k2', 'k1'] }),
    });
    assert.deepEqual(await result, { skills: want }, name);
    assert.deepEqual(db.docs.get(USAGE), { [USAGE_FIELD]: 1 }, name);
    assert.deepEqual(JSON.parse(model.calls[0].content).items, sent, name);
  }
});

test('a request whose first item is past the budget gets all nulls, with no count and no model call', async () => {
  const { db, model, result } = run(signedIn({ goals: GOALS, items: ITEMS }), {
    cfg: { ...config, MAX_SORT_CHARS: 9 },
  });
  assert.deepEqual(await result, { skills: [null, null, null] });
  assert.equal(db.docs.size, 0);
  assert.equal(model.calls.length, 0);
});

test('the shipped budget sends far fewer characters than the item and field caps allow', async () => {
  const full = 'x'.repeat(MAX_FIELD_CHARS);
  const items = Array.from({ length: config.MAX_SORT_ITEMS }, () => ({ surface: full, meaning: full, kind: full }));
  const { model, result } = run(signedIn({ goals: GOALS, items }), { model: fakeModel({ skills: [] }) });
  const { skills } = await result;
  const fit = Math.floor(config.MAX_SORT_CHARS / (3 * MAX_FIELD_CHARS));
  assert.ok(fit < config.MAX_SORT_ITEMS);
  assert.equal(skills.length, config.MAX_SORT_ITEMS);
  assert.equal(JSON.parse(model.calls[0].content).items.length, fit);
});

test('placeSkills puts null where an item was not sent', () => {
  const a = { surface: 'a', meaning: '', kind: '' };
  assert.deepEqual(placeSkills([], []), []);
  assert.deepEqual(placeSkills([null, null], []), [null, null]);
  assert.deepEqual(placeSkills([a, null, a], ['k1', null]), ['k1', null, null]);
  assert.deepEqual(placeSkills([null, a, a], ['k1', 'k2']), [null, 'k1', 'k2']);
});

// ---- the monthly cap ---------------------------------------------------------

test('each sort counts on jp_usage beside the month\'s other counts', async () => {
  const db = fakeDb({ [USAGE]: { extractions: 2, [USAGE_FIELD]: 4, crops: 1 } });
  await run(signedIn(), { db }).result;
  assert.deepEqual(db.docs.get(USAGE), { extractions: 2, [USAGE_FIELD]: 5, crops: 1 });
});

test('at the monthly cap the sort replies like a failed sort and never calls the model', async () => {
  const cap = config.MONTHLY_SKILL_SORT_CAP;
  const db = fakeDb({ [USAGE]: { [USAGE_FIELD]: cap } });
  const { model, result } = run(signedIn(), { db });
  await assert.rejects(result, rejectsWith('resource-exhausted'));
  assert.equal(model.calls.length, 0);
  assert.deepEqual(db.docs.get(USAGE), { [USAGE_FIELD]: cap });

  // One below the cap still sorts, and reaches it.
  const below = fakeDb({ [USAGE]: { [USAGE_FIELD]: cap - 1 } });
  await run(signedIn(), { db: below }).result;
  assert.deepEqual(below.docs.get(USAGE), { [USAGE_FIELD]: cap });
});

test('the cap counts per calendar month in UTC', async () => {
  const db = fakeDb({ 'users/u1/jp_usage/2026-11': { [USAGE_FIELD]: config.MONTHLY_SKILL_SORT_CAP } });
  assert.deepEqual((await run(signedIn(), { db }).result).skills, ['k1', 'k2', null]);
  assert.deepEqual(db.docs.get(USAGE), { [USAGE_FIELD]: 1 });
});

// ---- the reply ---------------------------------------------------------------

test('an id the request did not send is dropped to null', async () => {
  const model = fakeModel({ skills: ['k9', 'k2', 'k1'] });
  assert.deepEqual((await run(signedIn(), { model }).result).skills, [null, 'k2', 'k1']);
});

test('a short, long or odd reply still gives one entry per item', async () => {
  assert.deepEqual(readSkills({ skills: ['k1'] }, GOALS, 3), ['k1', null, null]);
  assert.deepEqual(readSkills({ skills: ['k1', 'k2', 'k1', 'k2'] }, GOALS, 3), ['k1', 'k2', 'k1']);
  assert.deepEqual(readSkills({ skills: [1, { id: 'k1' }, null] }, GOALS, 3), [null, null, null]);
  for (const doc of [null, [], { skills: 'k1' }, {}]) {
    assert.throws(() => readSkills(doc, GOALS, 3), (e) => e instanceof SortError && e.code === 'internal');
  }
});

test('a fenced JSON reply reads, and a reply that is not JSON fails', async () => {
  const fenced = fakeModel('```json\n{"skills": ["k2", null, null]}\n```');
  assert.deepEqual((await run(signedIn(), { model: fenced }).result).skills, ['k2', null, null]);
  await assert.rejects(run(signedIn(), { model: fakeModel('not json') }).result, rejectsWith('internal'));
});

test('a failed model call is unavailable, and its message is not passed on', async () => {
  const { db, result } = run(signedIn(), { model: fakeModel(new Error('secret-key-in-message')) });
  await assert.rejects(result, (e) => rejectsWith('unavailable')(e) && !e.message.includes('secret'));
  // The sort was counted before the call, as the extraction counts itself.
  assert.deepEqual(db.docs.get(USAGE), { [USAGE_FIELD]: 1 });
});

test('checkInput keeps only the fields the sort reads', () => {
  const out = checkInput({
    goals: [{ id: 'k1', canDo: 'Order', keyPhrase: 'x', extra: 1 }],
    items: [
      { surface: '水', meaning: 'water', kind: 'word', id: 'sheetA.水' },
      { surface: '', meaning: 'an untitled table', kind: 'table', id: 'sheetA.t0' },
      { surface: 'ねこ' },
    ],
  });
  assert.deepEqual(out, {
    goals: [{ id: 'k1', canDo: 'Order', keyPhrase: 'x' }],
    items: [
      { surface: '水', meaning: 'water', kind: 'word' },
      null,
      { surface: 'ねこ', meaning: '', kind: '' },
    ],
  });
});

// ---- the codebase ------------------------------------------------------------

test('config.js names the sort model and positive caps', () => {
  assert.match(config.SKILL_SORT_MODEL, /^[a-z0-9-]+\/[^/\s]+$/);
  for (const k of ['MONTHLY_SKILL_SORT_CAP', 'MAX_SORT_ITEMS', 'MAX_SORT_GOALS', 'MAX_SORT_CHARS', 'SKILL_SORT_MAX_TOKENS']) {
    assert.ok(Number.isInteger(config[k]) && config[k] >= 1, k);
  }
});

test('the module loads with no npm package, and its callable stays out of its plain exports', () => {
  const mod = require('./skills.js');
  assert.ok(!Object.keys(mod).includes('triggers'));
  assert.ok(Object.getOwnPropertyDescriptor(mod, 'triggers').get);
  const source = fs.readFileSync(path.join(__dirname, 'skills.js'), 'utf8');
  // firebase-functions loads only inside the getter's builder.
  const top = source.slice(0, source.indexOf('function buildTriggers'));
  assert.doesNotMatch(top, /require\('firebase-(functions|admin)/);
  assert.match(source, /sortSheetSkills: onCall\(/);
});
