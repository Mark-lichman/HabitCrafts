// The reread of one unread page: a learner gives a new photo or file for a page that the
// first read could not read (plan 2027-01-01-sheet-upload-flow, Task 1.4, PIN-6, PIN-17,
// PIN-18, PIN-26, PIN-30, PIN-32, PIN-36, A9).
//
// The contract the app reads:
// - The app uploads the new file to users/{uid}/sheets/{id}/retakes/{file}, with a new name
//   for each try, then calls `rereadSheetPage` with `{sheetId, page, file}`: the real page
//   number, and the file's base name.
// - The reply is a lean file of that page alone. A good read gives one record in `sheets` and
//   one page source in `pages`, whose `file` is `retakes/` and the base name. The function
//   saves the same data at users/{uid}/sheets/{id}/rereads/page-{n}.json first. A page that is
//   still not readable gives `sheets: []` and one `unread` entry, with the new reason and
//   source, and saves no file.
// - Every place in the record is on the real page, and each part id and pair key starts with
//   the page number.
// - If a good result for the page exists, the function returns it and reads nothing.
// - The function never writes lean.json or the material. The app merges the page.
// - A refusal is a callable error whose `details.reason` names it. Before any retake is used:
//   `sign-in`, `request`, `no-sheet`, `not-a-sheet`, `not-in-review`, `page-not-unread`,
//   `no-file`, `file-type`, `too-large`, `damaged`, `pdf-pages` (a PDF with more than one
//   page), `reading` (a live reservation), `no-retakes` and `day-limit`. After it:
//   `no-answer` (the retake comes back), `not-saved`, and `no-sheet` when the material was
//   deleted during the call. Any other failure is `internal` with no reason.
//
// The count is users/{uid}/jp_usage/sheet-{id}. The owner reads it, and only this file writes
// it. It never touches the month's usage document:
// - `retakesUsed`: the retakes that the model answered, also when the answer was empty,
//   broken or still not readable. At RETAKES_PER_SHEET (config.js) the function refuses.
// - `reservation`: {id, page, expiresAt, counted} while a call runs, else null. It is live
//   until `expiresAt`. A sheet holds one at a time. `counted` is true once the model answered.
// - `pages`: by page number, the {reason, source} of the last retake that was not readable.
// - `unanswered` and `unansweredDay`: the calls with no answer on that UTC day, at most
//   MAX_UNANSWERED_PER_DAY. A reservation that expired before an answer is one of them.
//
// The clients are parameters, as extract.js takes its clients, so reread.test.js runs with
// plain `node --test` and fakes. The `triggers` getter reads firebase-functions only when
// index.js asks for it.
'use strict';

const { randomUUID } = require('node:crypto');

const config = require('./config.js');
const lean = require('./lean.js');
const {
  ENTRY_FIELDS,
  ExtractError,
  MODEL_REASONS,
  PDF_TYPE,
  STATUS,
  filePart,
  isObject,
  isSafeSegment,
  materialPath,
  openFile,
  openRouterModel,
  pageContent,
  pageSource,
  pageType,
  parseReply,
  readPromptFile,
  resultPath,
  retakesFolder,
  sheetFolder,
  stampPages,
  systemMessage,
  withDeadline,
} = require('./extract.js');

// The time from the call's start by which the model must answer. It stays below
// timeoutSeconds below, because the result is saved after the answer.
const REREAD_DEADLINE_MS = 150000;
// How long a reservation stays live. It outlasts the function timeout, so a running call
// never loses it, and a killed call frees the sheet soon after.
const RESERVATION_MS = 200000;

// The code is a Firebase callable code. The reason goes to the app in the error's details.
// The cause, when there is one, is the error behind this one. It goes to the log only.
class RereadError extends Error {
  constructor(code, reason, message, cause) {
    super(message);
    this.name = 'RereadError';
    this.code = code;
    this.reason = reason;
    this.cause = cause;
  }
}

/** The count document of one sheet's retakes. */
function countPath(uid, sheetId) {
  return `users/${uid}/jp_usage/sheet-${sheetId}`;
}

/** The saved result of a good reread of [page]. */
function rereadPath(uid, sheetId, page) {
  return `${sheetFolder(uid, sheetId)}rereads/page-${page}.json`;
}

function dayKey(ms) {
  return new Date(ms).toISOString().slice(0, 10);
}

/** A stored time in milliseconds: a Date, or the Timestamp that Firestore gives back. */
function millis(time) {
  return typeof time.toMillis === 'function' ? time.toMillis() : time.getTime();
}

function callerUid(request) {
  const auth = request && request.auth;
  const provider = auth && auth.token && auth.token.firebase && auth.token.firebase.sign_in_provider;
  if (!auth || typeof auth.uid !== 'string' || !auth.uid || provider === 'anonymous') {
    throw new RereadError('unauthenticated', 'sign-in', 'sign in to read a page again');
  }
  return auth.uid;
}

function checkInput(data, cfg) {
  const { sheetId, page, file } = isObject(data) ? data : {};
  if (!isSafeSegment(sheetId) || !isSafeSegment(file)
      || !Number.isInteger(page) || page < 1 || page > cfg.PAGE_CAP) {
    throw new RereadError('invalid-argument', 'request', 'the request is not {sheetId, page, file}');
  }
  return { sheetId, page, file };
}

/** Why the material in [snap] is not a sheet in review, or null. The rules let a client set
 * any status on a material of another kind, so the kind is checked too. */
function materialRefusal(snap) {
  if (!snap.exists) return new RereadError('not-found', 'no-sheet', 'no such sheet');
  const { kind, status } = snap.data();
  if (kind !== 'sheet') {
    return new RereadError('failed-precondition', 'not-a-sheet', 'the material is not a sheet');
  }
  if (status !== STATUS.review) {
    return new RereadError('failed-precondition', 'not-in-review', 'the sheet is not in review');
  }
  return null;
}

/** The JSON file [name], or null when there is none or it is not JSON. */
async function readJson(bucket, name) {
  let bytes;
  try {
    [bytes] = await bucket.file(name).download();
  } catch (err) {
    if (err && err.code === 404) return null;
    throw err;
  }
  try {
    return JSON.parse(Buffer.from(bytes).toString('utf8'));
  } catch {
    return null;
  }
}

/** The good result saved for [page], or null. */
async function savedResult(bucket, uid, sheetId, page) {
  const doc = await readJson(bucket, rereadPath(uid, sheetId, page));
  const good = doc !== null && !lean.errors(doc).length && Array.isArray(doc.pages)
    && doc.pages.some((source) => source.page === page);
  return good ? doc : null;
}

/** The retake file [name], opened and checked: {part, source}. */
async function openRetake(bucket, folder, name, { pdf, maxBytes }) {
  const [files] = await bucket.getFiles({ prefix: `${folder}${name}` });
  const file = files.find((f) => f.name === `${folder}${name}`);
  if (!file) throw new RereadError('failed-precondition', 'no-file', 'the new file is not uploaded');
  const bad = (reason, why) => new RereadError('invalid-argument', reason, why);
  if (pageType(file) === null) throw bad('file-type', 'the new file is no PDF or picture');
  const opened = await openFile(file, { pdf, maxBytes });
  if (opened.reason) throw bad(opened.reason, `the new file is ${opened.reason}`);
  if (opened.type === PDF_TYPE && opened.count !== 1) {
    throw bad('pdf-pages', 'the new PDF has more than one page');
  }
  return { part: filePart(opened.type, name, opened.bytes), source: pageSource(file) };
}

/** Reserves a retake for [page] under [id], or throws why it cannot. */
async function reserve({ db, ref, materialRef, id, page, at, cfg }) {
  const refusal = await db.runTransaction(async (tx) => {
    const wrong = materialRefusal(await tx.get(materialRef));
    if (wrong) return wrong;
    const snap = await tx.get(ref);
    const data = snap.exists ? snap.data() : {};
    const today = dayKey(at);
    const old = data.reservation || null;
    if (old && millis(old.expiresAt) > at) {
      return new RereadError('failed-precondition', 'reading', 'the app reads a page of this sheet now');
    }
    const used = data.retakesUsed || 0;
    if (used >= cfg.RETAKES_PER_SHEET) {
      return new RereadError('resource-exhausted', 'no-retakes', 'the sheet has no retake left');
    }
    let unanswered = data.unansweredDay === today ? data.unanswered : 0;
    // A call that was killed before an answer never said so.
    if (old && !old.counted && dayKey(millis(old.expiresAt)) === today) unanswered += 1;
    if (unanswered >= cfg.MAX_UNANSWERED_PER_DAY) {
      return new RereadError('resource-exhausted', 'day-limit', 'too many calls with no answer today');
    }
    tx.set(ref, {
      retakesUsed: used,
      reservation: { id, page, expiresAt: new Date(at + cfg.RESERVATION_MS), counted: false },
      pages: data.pages || {},
      unanswered,
      unansweredDay: today,
    });
    return null;
  });
  if (refusal) throw refusal;
}

/** Changes the count document to what [change] gives, while the reservation [id] holds it. So
 * a document that account delete removed never comes back. Best effort: a reservation that
 * stays behind expires, and reserve() then reads what it says. */
async function changeReserved(db, ref, id, change) {
  try {
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const data = snap.exists ? snap.data() : {};
      if (!data.reservation || data.reservation.id !== id) return;
      tx.set(ref, { ...data, ...change(data) });
    });
  } catch {
    // The learner still gets the page, or the failure that the caller throws.
  }
}

/** Counts the answered retake, once. */
function countAnswer(data) {
  if (data.reservation.counted) return {};
  return { retakesUsed: data.retakesUsed + 1, reservation: { ...data.reservation, counted: true } };
}

/** The reply's records as one record with the id [id], or null when a field to join is no
 * list: stampPages reads only lists, so a join would hide places that it did not stamp. */
function joinRecords(sheets, id) {
  if (!Array.isArray(sheets) || !sheets.every(isObject)) return null;
  const record = { ...sheets[0], id };
  for (const next of sheets.slice(1)) {
    for (const field of ['notes', 'parts', ...ENTRY_FIELDS]) {
      if (next[field] === undefined) continue;
      if (![record[field] ?? [], next[field]].every(Array.isArray)) return null;
      record[field] = [].concat(record[field] ?? [], next[field]);
    }
  }
  return record;
}

/** The answer [text] for [page] as the lean file the callable returns. Anything but a valid
 * record gives the page back as unread: the app never guesses. */
function readAnswer(text, { sheetId, page, file, source }) {
  const unread = (reason) => ({
    sheets: [],
    unread: [{ page, reason: MODEL_REASONS.includes(reason) ? reason : 'unclear', source }],
  });
  let doc;
  try {
    doc = stampPages(parseReply(text), [page]);
  } catch {
    return unread();
  }
  if (!isObject(doc)) return unread();
  const listed = doc.unread === undefined ? [] : [].concat(doc.unread);
  if (listed.length) return unread(listed[0] && listed[0].reason);
  const result = {
    sheets: [joinRecords(doc.sheets, sheetId)],
    pages: [{ page, file, place: 1 }],
  };
  return lean.errors(result).length ? unread() : result;
}

/**
 * The whole callable body. `request` is the onCall request ({ auth, data }).
 * deps: { db, bucket, model, pdf, now?, prompt?, config? }
 * - db, bucket, model, now, prompt: as extract.js takes them.
 * - pdf: { pageCount(bytes) }.
 * - config: overrides for config.js values, REREAD_DEADLINE_MS and RESERVATION_MS.
 */
async function rereadPage(request, deps) {
  const cfg = { ...config, REREAD_DEADLINE_MS, RESERVATION_MS, ...(deps.config || {}) };
  const { db, bucket, model, pdf } = deps;
  const now = deps.now || (() => new Date());
  const started = now();
  const uid = callerUid(request);
  const { sheetId, page, file } = checkInput(request.data, cfg);

  const materialRef = db.doc(materialPath(uid, sheetId));
  const wrong = materialRefusal(await materialRef.get());
  if (wrong) throw wrong;
  const sheet = await readJson(bucket, resultPath(uid, sheetId));
  if (!isObject(sheet) || !Array.isArray(sheet.unread)
      || !sheet.unread.some((u) => isObject(u) && u.page === page)) {
    throw new RereadError('failed-precondition', 'page-not-unread', 'the page is not on the unread list');
  }
  const earlier = await savedResult(bucket, uid, sheetId, page);
  if (earlier) return earlier;

  const folder = retakesFolder(uid, sheetId);
  const { part, source } = await openRetake(bucket, folder, file, { pdf, maxBytes: cfg.MAX_PAGE_BYTES });
  const prompt = deps.prompt !== undefined ? deps.prompt : readPromptFile();
  if (!prompt) throw new Error('the deploy holds no prompt.md');

  const ref = db.doc(countPath(uid, sheetId));
  const id = randomUUID();
  await reserve({ db, ref, materialRef, id, page, at: now().getTime(), cfg });
  const change = (fn) => changeReserved(db, ref, id, fn);

  // Deletes what this call leaves in Storage when the material is gone.
  const stopIfGone = async () => {
    let gone = false;
    try {
      gone = !(await materialRef.get()).exists;
    } catch {
      // Not known to be gone, so nothing is deleted.
    }
    if (!gone) return;
    for (const name of [rereadPath(uid, sheetId, page), `${folder}${file}`]) {
      try {
        await bucket.file(name).delete({ ignoreNotFound: true });
      } catch {
        // A failed clean-up must not hide why the call stopped.
      }
    }
    throw new RereadError('not-found', 'no-sheet', 'the sheet was deleted');
  };

  let text;
  try {
    // Another call may have saved this page between the first look and the reservation.
    const late = await savedResult(bucket, uid, sheetId, page);
    if (late) {
      await change(() => ({ reservation: null }));
      return late;
    }
    const reply = await withDeadline(model.complete({
      model: cfg.EXTRACTOR_MODEL,
      system: systemMessage(String(prompt)),
      content: pageContent([{ part, pages: [page] }]),
      maxTokens: cfg.MAX_OUTPUT_TOKENS,
    }), cfg.REREAD_DEADLINE_MS - (now() - started));
    text = reply.text;
  } catch (err) {
    // `malformed` is an answer with no text in it, unless `noAnswer` says that the reply held
    // no message. Every other failure is no answer.
    if (err.noAnswer || !(err instanceof ExtractError && err.failure === 'malformed')) {
      await change((data) => ({ reservation: null, unanswered: data.unanswered + 1 }));
      await stopIfGone();
      throw new RereadError('unavailable', 'no-answer', 'the model gave no answer', err);
    }
  }

  await change(countAnswer);
  const result = readAnswer(text, { sheetId, page, file: `retakes/${file}`, source });
  const [unread] = result.unread || [];
  let saveError = null;
  if (!unread) {
    try {
      await bucket.file(rereadPath(uid, sheetId, page)).save(JSON.stringify(result, null, 2), {
        contentType: 'application/json',
        resumable: false,
      });
    } catch (err) {
      saveError = err;
    }
  }
  await change((data) => {
    const { [page]: last, ...others } = data.pages;
    const reason = unread ? { reason: unread.reason, source: unread.source } : saveError && last;
    return {
      ...countAnswer(data),
      reservation: null,
      pages: reason ? { ...others, [page]: reason } : others,
    };
  });
  await stopIfGone();
  if (saveError) {
    throw new RereadError('internal', 'not-saved', 'the result could not be saved', saveError);
  }
  return result;
}

let cachedTriggers = null;

/** The callable, built on first read, so this file loads with no npm package (index.js
 * reads `triggers`; the tests never do). */
function buildTriggers() {
  const { onCall, HttpsError } = require('firebase-functions/v2/https');
  const logger = require('firebase-functions/logger');
  const { defineSecret } = require('firebase-functions/params');
  const admin = require('firebase-admin');
  const { pdfLibRenderer } = require('./pictures.js');
  if (!admin.apps.length) admin.initializeApp();
  const providerKey = defineSecret(config.PROVIDER_KEY_SECRET);

  return {
    rereadSheetPage: onCall(
      {
        region: 'us-central1',
        secrets: [providerKey],
        timeoutSeconds: 180,
        // One page at MAX_PAGE_BYTES, held as extract.js holds its pages. reread.test.js
        // checks this setting against it.
        memory: '512MiB',
        // One call per instance, because the memory holds one page.
        concurrency: 1,
        maxInstances: 10,
      },
      async (request) => {
        try {
          const result = await rereadPage(request, {
            db: admin.firestore(),
            bucket: admin.storage().bucket(),
            pdf: pdfLibRenderer(),
            model: openRouterModel({
              key: providerKey.value(),
              // A call past the deadline is cut, so the provider stops too.
              httpPost: (url, init) => fetch(url, {
                ...init,
                signal: AbortSignal.timeout(REREAD_DEADLINE_MS),
              }),
            }),
          });
          // The page and the outcome only: never the file or the records.
          logger.info('rereadSheetPage', {
            uid: request.auth.uid,
            sheetId: request.data.sheetId,
            page: request.data.page,
            readable: !result.unread,
          });
          return result;
        } catch (err) {
          // The SDK logs only errors that are not HttpsError, so log the cause here.
          if (err instanceof RereadError) {
            logger.warn('rereadSheetPage refused', {
              code: err.code,
              reason: err.reason,
              cause: err.cause && err.cause.message,
            });
            throw new HttpsError(err.code, err.message, { reason: err.reason });
          }
          logger.error('rereadSheetPage failed', err);
          throw new HttpsError('internal', 'rereadSheetPage failed');
        }
      },
    ),
  };
}

module.exports = {
  REREAD_DEADLINE_MS,
  RESERVATION_MS,
  RereadError,
  countPath,
  rereadPage,
  rereadPath,
};

Object.defineProperty(module.exports, 'triggers', {
  enumerable: false,
  get() {
    if (!cachedTriggers) cachedTriggers = buildTriggers();
    return cachedTriggers;
  },
});
