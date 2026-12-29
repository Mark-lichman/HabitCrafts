// The skill sort: places a learner's own sheet items under the small goals the learner
// links the sheet to (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D3, PIN-3,
// OPM SD4 Skill Mapping).
//
// The contract the app reads (lib/quiet_room/sheets/goal_linking_widget.dart):
// - The callable `sortSheetSkills` takes `{goals, items}`: the linked small goals, each
//   `{id, canDo, keyPhrase}`, and the sheet's items, each `{surface, meaning, kind}`. No
//   item id is sent: the reply is in item order.
// - It accepts only a signed-in caller. No sign-in, or an anonymous one, is refused before
//   anything else runs.
// - A request with no goal, no item, more than MAX_SORT_GOALS goals or more than
//   MAX_SORT_ITEMS items (config.js), or a field that is not text, is refused before
//   the count. So is a goal with a blank id or a field longer than MAX_FIELD_CHARS.
// - An item with a blank surface, or a field longer than MAX_FIELD_CHARS, costs only that
//   item: it is never sent to the model, and its reply entry is null. The other items sort.
//   A request whose items are all like that gets all nulls, with no count and no model call.
// - The items sent share one budget, MAX_SORT_CHARS (config.js): the sum of surface, meaning
//   and kind lengths. The first item that does not fit, and every item after it, is never
//   sent to the model, and its reply entry is null, as for an item the sort cannot read.
// - Each sort adds 1 to `skillSorts` on users/{uid}/jp_usage/{yyyy-mm}, which only the
//   server writes, before the model call. At MONTHLY_SKILL_SORT_CAP the sort is never sent
//   to the model, and the callable throws `resource-exhausted`, as a failed sort throws.
//   The app saves an empty map for any failure, so every item goes to the sheet skill.
// - The reply is `{skills: [...]}`, one entry per item: a goal id the request sent, or
//   null. An id the request did not send is dropped to null.
//
// The model client is a parameter, as extract.js takes its clients, so skills.test.js runs
// with plain `node --test` and a stub (PIN-16). The `triggers` getter reads
// firebase-functions only when index.js asks for it.
'use strict';

const config = require('./config.js');
const { openRouterModel, parseReply, usagePath } = require('./extract.js');

// The longest goal id, can-do line, key phrase, surface, meaning or kind the sort takes.
const MAX_FIELD_CHARS = 500;

// The usage field each sort adds to.
const USAGE_FIELD = 'skillSorts';

const SYSTEM_PROMPT = [
  'You sort the items of a learner\'s study sheet under the learner\'s goals.',
  'Each goal is a can-do line with a key phrase the learner plans to say.',
  'For each item, name the one goal it helps the most, or null when it helps none.',
  'Reply with JSON only: {"skills": [<goal id or null>, ...]}, one entry per item, in item',
  'order. Use only the goal ids given.',
].join(' ');

// Error codes are Firebase callable codes, so the trigger maps them 1:1 to HttpsError.
class SortError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'SortError';
    this.code = code;
  }
}

function text(value, { required }) {
  if (typeof value !== 'string' || value.length > MAX_FIELD_CHARS) return null;
  if (required && !value.trim()) return null;
  return value;
}

const isText = (value) => typeof value === 'string';
const fits = (value) => value.length <= MAX_FIELD_CHARS;

/** The goals and items of [data], or a SortError `invalid-argument`. An item the sort
 * cannot read (a blank surface, or a field longer than MAX_FIELD_CHARS) is null at its
 * position, so one such item never refuses the request. Once the readable items pass
 * cfg.MAX_SORT_CHARS, that item and every later one is null too. */
function checkInput(data, cfg = config) {
  const bad = (why) => new SortError('invalid-argument', why);
  if (!data || typeof data !== 'object') throw bad('the request holds no goals and items');
  const { goals, items } = data;
  if (!Array.isArray(goals) || goals.length === 0) throw bad('the request holds no goal');
  if (goals.length > cfg.MAX_SORT_GOALS) throw bad('the request holds too many goals');
  if (!Array.isArray(items) || items.length === 0) throw bad('the request holds no item');
  if (items.length > cfg.MAX_SORT_ITEMS) throw bad('the request holds too many items');
  const outGoals = goals.map((g) => {
    const id = g && text(g.id, { required: true });
    const canDo = g && text(g.canDo, { required: false });
    const keyPhrase = g && text(g.keyPhrase === undefined ? '' : g.keyPhrase, { required: false });
    if (id === null || canDo === null || keyPhrase === null || !g) throw bad('a goal is not {id, canDo, keyPhrase}');
    return { id, canDo, keyPhrase };
  });
  if (new Set(outGoals.map((g) => g.id)).size !== outGoals.length) throw bad('two goals share an id');
  let chars = 0;
  let spent = false;
  const outItems = items.map((i) => {
    const fields = i ? [i.surface, i.meaning === undefined ? '' : i.meaning, i.kind === undefined ? '' : i.kind] : [];
    if (!i || !fields.every(isText)) throw bad('an item is not {surface, meaning, kind}');
    const [surface, meaning, kind] = fields;
    if (!surface.trim() || !fields.every(fits)) return null;
    const size = surface.length + meaning.length + kind.length;
    if (spent || chars + size > cfg.MAX_SORT_CHARS) {
      spent = true;
      return null;
    }
    chars += size;
    return { surface, meaning, kind };
  });
  return { goals: outGoals, items: outItems };
}

/** The reply for [items] (checkInput's, with null for an item that is not sent) from
 * [sorted], the entries of the items that were sent, in order: null at each position that
 * was not sent. */
function placeSkills(items, sorted) {
  let next = 0;
  return items.map((i) => (i === null ? null : sorted[next++]));
}

/** The user message: the goals, then the items numbered from 0. */
function sortContent(goals, items) {
  return JSON.stringify({
    goals: goals.map((g) => ({ id: g.id, canDo: g.canDo, keyPhrase: g.keyPhrase })),
    items: items.map((i, n) => ({ n, surface: i.surface, meaning: i.meaning, kind: i.kind })),
  });
}

/** One goal id the request sent, or null, per item, from the model's reply [doc]. */
function readSkills(doc, goals, count) {
  const sent = new Set(goals.map((g) => g.id));
  const skills = doc && typeof doc === 'object' && !Array.isArray(doc) ? doc.skills : null;
  if (!Array.isArray(skills)) throw new SortError('internal', 'the model reply holds no skills list');
  return Array.from({ length: count }, (_, n) => {
    const id = skills[n];
    return typeof id === 'string' && sent.has(id) ? id : null;
  });
}

/** Counts one sort on [usageRef], unless the month's count is at the cap. Returns false at
 * the cap, and then counts nothing. */
async function countSort(db, usageRef, cap) {
  return db.runTransaction(async (tx) => {
    const usage = await tx.get(usageRef);
    const used = (usage.exists && Number(usage.data()[USAGE_FIELD])) || 0;
    if (used >= cap) return false;
    tx.set(usageRef, { skillSorts: used + 1 }, { merge: true });
    return true;
  });
}

/**
 * The whole callable body. `request` is the onCall request ({ auth, data }).
 * deps:
 * - db: Firestore (doc(path), runTransaction(fn)), as the admin SDK gives it.
 * - model: { complete({model, system, content, maxTokens}) -> {text} } (openRouterModel).
 * - now: the clock, for the usage month.
 * - cfg: config.js, or a test's copy.
 */
async function sortSkills(request, { db, model, now = () => new Date(), cfg = config }) {
  const auth = request && request.auth;
  const provider = auth && auth.token && auth.token.firebase && auth.token.firebase.sign_in_provider;
  if (!auth || typeof auth.uid !== 'string' || !auth.uid || provider === 'anonymous') {
    throw new SortError('unauthenticated', 'sign in to sort a sheet');
  }
  const { goals, items: checked } = checkInput(request.data, cfg);
  const items = checked.filter((i) => i !== null);
  // Nothing to send: every item goes to the sheet skill, and no sort is counted.
  if (items.length === 0) return { skills: placeSkills(checked, []) };
  const usageRef = db.doc(usagePath(auth.uid, now()));
  if (!(await countSort(db, usageRef, cfg.MONTHLY_SKILL_SORT_CAP))) {
    throw new SortError('resource-exhausted', 'the monthly skill sort cap is reached');
  }
  let reply;
  try {
    reply = await model.complete({
      model: cfg.SKILL_SORT_MODEL,
      system: SYSTEM_PROMPT,
      content: sortContent(goals, items),
      maxTokens: cfg.SKILL_SORT_MAX_TOKENS,
    });
  } catch {
    // The message of a model error can echo request details, so it is not passed on.
    throw new SortError('unavailable', 'the model call did not complete');
  }
  let doc;
  try {
    doc = parseReply(reply && reply.text);
  } catch {
    throw new SortError('internal', 'the model reply is not JSON');
  }
  return { skills: placeSkills(checked, readSkills(doc, goals, items.length)) };
}

let cachedTriggers = null;

/** The callable, built on first read, so this file loads with no npm package (index.js
 * reads `triggers`; the tests never do). */
function buildTriggers() {
  const { onCall, HttpsError } = require('firebase-functions/v2/https');
  const logger = require('firebase-functions/logger');
  const { defineSecret } = require('firebase-functions/params');
  const admin = require('firebase-admin');
  if (!admin.apps.length) admin.initializeApp();
  const providerKey = defineSecret(config.PROVIDER_KEY_SECRET);

  return {
    sortSheetSkills: onCall(
      {
        region: 'us-central1',
        secrets: [providerKey],
        timeoutSeconds: 60,
        memory: '256MiB',
        maxInstances: 5,
      },
      async (request) => {
        try {
          const result = await sortSkills(request, {
            db: admin.firestore(),
            model: openRouterModel({
              key: providerKey.value(),
              // A stalled provider connection aborts after 25 s, inside the app's wait.
              httpPost: (url, init) => fetch(url, { ...init, signal: AbortSignal.timeout(25000) }),
            }),
          });
          // Counts only: never the goals or the items.
          logger.info('sortSheetSkills', {
            uid: request.auth.uid,
            items: result.skills.length,
            placed: result.skills.filter((s) => s !== null).length,
          });
          return result;
        } catch (err) {
          // The SDK logs only errors that are not HttpsError, so log the cause here.
          if (err instanceof SortError) {
            logger.warn('sortSheetSkills refused', { code: err.code, message: err.message });
            throw new HttpsError(err.code, err.message);
          }
          logger.error('sortSheetSkills failed', err);
          throw new HttpsError('internal', 'sortSheetSkills failed');
        }
      },
    ),
  };
}

module.exports = {
  MAX_FIELD_CHARS,
  SYSTEM_PROMPT,
  SortError,
  USAGE_FIELD,
  checkInput,
  placeSkills,
  readSkills,
  sortContent,
  sortSkills,
};

Object.defineProperty(module.exports, 'triggers', {
  enumerable: false,
  get() {
    if (!cachedTriggers) cachedTriggers = buildTriggers();
    return cachedTriggers;
  },
});
