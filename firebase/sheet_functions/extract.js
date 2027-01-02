// The sheet extraction: read an uploaded sheet's pages, ask the model for the
// lean records, check them, and write them (plan
// 2026-12-16-sheet-upload-and-extraction, Task 2, D1, D2, D8, PIN-1, PIN-2).
//
// The contract the app reads:
// - The app uploads the sheet's pages, PDFs or pictures, under
//   users/{uid}/sheets/{id}/, then adds the material users/{uid}/jp_materials/{id}
//   with kind `sheet` and status `extracting` (or no status). Adding the
//   material starts the extraction (index.js). To try again after `failed`,
//   the app deletes the material and adds it again. A run killed at the
//   function timeout (`timeoutSeconds` in index.js) leaves `extracting` with
//   no status written. So the app shows a sheet still extracting that long
//   after `extractionStartedAt` (or after `addedAt` when unclaimed) as failed,
//   and retries it the same way. It reads `extractionStartedAt` on its own
//   clock through the gap between `addedAt` and the server's `addedServerAt`
//   (SheetJob.deadline, lib/quiet_room/sheets/sheet_upload.dart).
// - The records sit at users/{uid}/sheets/{id}/lean.json, one lean file.
// - The material's `status` moves through `extracting`, then `review` or
//   `failed`, which this file writes, and `ready`, which the app writes at
//   Looks right. A failed material names why in `failure`: `cap`, `no-pages`,
//   `no-prompt`, `model`, `malformed`, `invalid` or `empty`.
// - When the upload holds more pages than PAGE_CAP, the function reads only
//   the first PAGE_CAP, in file name order, and records `cutPages: {read: n}`
//   on the material: pages 1 to n are in the result, and the rest were cut.
// - `readStep` on the material names the stage that runs: `reading` (the
//   pages), `finding` (the model call), then `building` (the checks and the
//   save). A failed write of it never fails the sheet (plan
//   2027-01-01-sheet-upload-flow, PIN-10).
// - Each extraction that starts adds 1 to `extractions` on
//   users/{uid}/jp_usage/{yyyy-mm}, which only the server writes. The count
//   comes before the pages are read, so a sheet with no readable page also
//   counts (PIN-41). At MONTHLY_EXTRACTION_CAP the function stops before the
//   count.
// - After the model's records pass lean.errors(), a second, count-only call
//   reads the same pages with the same model and count_prompt.md (plan
//   2026-12-19-navigation-and-journeys, Task 20). It adds 1 to `countChecks`
//   on the same usage document before it starts. Its counts reach
//   lean.warnings(), which names each gap in a warning that starts with
//   `count gap:` (lean.COUNT_GAP). The count call is best effort: a failed,
//   unreadable or late reply only drops the count gaps, never the sheet. It
//   must end within RUN_BUDGET_MS of the claim, inside the function timeout.
//   With no sheet record in the result, the count call does not run.
// - The material's `warnings`, when there are any, list what may give a try's
//   answer away and what the records may have missed.
// - A page is a PDF or an image of a type in IMAGE_TYPES. A folder with no such file
//   fails with `no-pages`, before the count. A file over MAX_PAGE_BYTES is still a
//   page. A file past the page cap is never sized or read.
// - A file the server cannot open takes one page number and goes on the
//   result's `unread` list: `too-large` when it is over MAX_PAGE_BYTES, else
//   `damaged`. The other pages continue. The model adds the pages it cannot
//   read. Each unread page carries its `source`: `pdf`, `photo` (Storage
//   custom metadata `source: camera`) or `picture` (PIN-5, PIN-39). A sheet
//   with no readable page also goes to `review` (PIN-35). So does a sheet with
//   an unread page when the model finds nothing on its other pages, so the
//   learner can retake the unread page. With no unread page, a sheet on which
//   the model finds nothing fails with `empty`.
// - Every page number in the result is the real page: the place among the
//   sheet's pages, in file name order, with the unread pages counted (PIN-30).
//   Each part id and pair key starts with that number. `pages` names the file
//   and the place in it of every page, unread ones too (PIN-31).
// - reread.js reads one unread page again, from a new file.
// - If the material is deleted while the extraction runs, the function
//   deletes the lean.json it wrote.
// - Goal links sit in the material's `goalIds` list, which the app writes.
//
// The model reads the PDF pages and pictures directly, so nothing here renders
// a page. Nothing here imports an npm package or touches the network on its
// own: index.js passes the Firestore, Storage, model and PDF clients, so
// extract.test.js runs with plain `node --test` and fakes (PIN-16).
'use strict';

const fs = require('node:fs');
const path = require('node:path');

const config = require('./config.js');
const lean = require('./lean.js');

const PROMPT_FILE = path.join(__dirname, 'prompt.md');
const COUNT_PROMPT_FILE = path.join(__dirname, 'count_prompt.md');
const RESULT_FILE = 'lean.json';
const RETAKES_FOLDER = 'retakes';
// The count reply is one small JSON object per sheet record.
const COUNT_MAX_TOKENS = 1000;
// The time from the claim by which the count call must end. It stays below timeoutSeconds
// in index.js (extract.test.js checks it), because the result is written after the call.
const RUN_BUDGET_MS = 280000;

const STATUS = Object.freeze({
  extracting: 'extracting',
  review: 'review',
  failed: 'failed',
  ready: 'ready',
});

const IMAGE_TYPES = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.gif': 'image/gif',
};
const PDF_TYPE = 'application/pdf';

// The stages of a read that the app shows, in order (readStep in the contract above).
const READ_STEP = Object.freeze({ reading: 'reading', finding: 'finding', building: 'building' });
// The reasons the model may give for a page it cannot read. The server gives the others.
const MODEL_REASONS = ['blurry', 'too-small', 'unclear'];
// The lists of a sheet record whose records are its entries.
const ENTRY_FIELDS = ['items', 'examples', 'patterns', 'tables'];

class ExtractError extends Error {
  constructor(failure, message) {
    super(message);
    this.name = 'ExtractError';
    this.failure = failure;
  }
}

function materialPath(uid, sheetId) {
  return `users/${uid}/jp_materials/${sheetId}`;
}

function sheetFolder(uid, sheetId) {
  return `users/${uid}/sheets/${sheetId}/`;
}

function resultPath(uid, sheetId) {
  return `${sheetFolder(uid, sheetId)}${RESULT_FILE}`;
}

/** Where the app uploads a new file for one unread page. Files here are never sheet pages. */
function retakesFolder(uid, sheetId) {
  return `${sheetFolder(uid, sheetId)}${RETAKES_FOLDER}/`;
}

/** True when [id] is a non-empty string that a path reader cannot treat as a step
 * up, the current folder, or a folder break: not '.' or '..', and no '/' or '\'. */
function isSafeSegment(id) {
  if (typeof id !== 'string' || !id) return false;
  if (id === '.' || id === '..') return false;
  return !id.includes('/') && !id.includes('\\');
}

/** The usage document's month, yyyy-mm in UTC. */
function monthKey(date) {
  return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, '0')}`;
}

function usagePath(uid, date) {
  return `users/${uid}/jp_usage/${monthKey(date)}`;
}

/** True if the material is a sheet the function has not started yet. */
function waiting(material) {
  return Boolean(material)
    && material.kind === 'sheet'
    && (material.status === undefined || material.status === null
      || material.status === STATUS.extracting)
    && !material.extractionStartedAt;
}

/** The page type of a stored file: PDF_TYPE, a value of IMAGE_TYPES, or null for any other
 * file. A declared image type outside IMAGE_TYPES (HEIC, SVG) is not a page type. */
function pageType(file) {
  const ext = path.extname(file.name).toLowerCase();
  const declared = (file.metadata && file.metadata.contentType) || '';
  if (declared === PDF_TYPE || ext === '.pdf') return PDF_TYPE;
  if (Object.values(IMAGE_TYPES).includes(declared)) return declared;
  return IMAGE_TYPES[ext] || null;
}

/** True when the stored file's size is over [max] bytes. */
function tooLarge(file, max) {
  return Number(file.metadata && file.metadata.size) > max;
}

/** The sheet's page files, in name order (page-2 before page-10). Results such as lean.json
 * and the files in a subfolder (voices, pictures, retakes, rereads) are not pages. */
async function pageFiles(bucket, uid, sheetId) {
  const folder = sheetFolder(uid, sheetId);
  const [files] = await bucket.getFiles({ prefix: folder });
  return files
    .filter((f) => {
      const rest = f.name.slice(folder.length);
      return rest && !rest.includes('/') && rest !== RESULT_FILE && pageType(f) !== null;
    })
    .sort((a, b) => a.name.localeCompare(b.name, 'en', { numeric: true }));
}

/** How the learner added the page file (lean.PAGE_SOURCES). The app sets the Storage custom
 * metadata `source: camera` on a camera photo. */
function pageSource(file) {
  if (pageType(file) === PDF_TYPE) return 'pdf';
  const custom = file.metadata && file.metadata.metadata;
  return custom && custom.source === 'camera' ? 'photo' : 'picture';
}

/** The picture type that [bytes] hold, by their first bytes, or null when they hold none of
 * IMAGE_TYPES. A file's name or declared type can be wrong, and the provider refuses the
 * whole request for one such picture. */
function pictureType(bytes) {
  const head = Buffer.from(bytes.subarray(0, 12)).toString('latin1');
  if (head.startsWith('\xff\xd8\xff')) return 'image/jpeg';
  if (head.startsWith('\x89PNG\r\n\x1a\n')) return 'image/png';
  if (/^GIF8[79]a/.test(head)) return 'image/gif';
  if (/^RIFF[\s\S]{4}WEBP/.test(head)) return 'image/webp';
  return null;
}

/** A page file as {type, bytes, count}, [count] its pages, or {reason} when the server cannot
 * open it: `too-large` or `damaged`. A file listed over [maxBytes] is never downloaded. */
async function openFile(file, { pdf, maxBytes }) {
  if (tooLarge(file, maxBytes)) return { reason: 'too-large' };
  try {
    const [bytes] = await file.download();
    // The listing came first, so the owner may have replaced the file since.
    if (bytes.length > maxBytes) return { reason: 'too-large' };
    const type = pageType(file) === PDF_TYPE ? PDF_TYPE : pictureType(bytes);
    const count = type === PDF_TYPE ? await pdf.pageCount(bytes) : 1;
    return type && count >= 1 ? { type, bytes, count } : { reason: 'damaged' };
  } catch {
    return { reason: 'damaged' };
  }
}

/** The message part that carries a page file to the model. */
function filePart(type, name, bytes) {
  const url = `data:${type};base64,${Buffer.from(bytes).toString('base64')}`;
  return type === PDF_TYPE
    ? { type: 'file', file: { filename: name, file_data: url } }
    : { type: 'image_url', image_url: { url } };
}

/** The sheet's pages up to [cap], numbered from 1 in file name order:
 * - parts: the files to send, each {part, pages}, [pages] the real numbers of its pages.
 * - sources: {page, file, place} for every page (the lean contract's `pages`).
 * - unread: {page, reason, source} for each file the server cannot open. It takes one number.
 * - sourceOf: how the learner added each page, by page number.
 * - read: how many pages have a number. cut: true when the upload holds a page past the cap.
 * A file that starts past the cap is never downloaded. A PDF that crosses the cap is cut with
 * pdf.firstPages(). */
async function readPages(files, { pdf, cap, maxBytes = config.MAX_PAGE_BYTES }) {
  const out = { parts: [], sources: [], unread: [], sourceOf: new Map(), read: 0, cut: false };
  for (const file of files) {
    if (out.read >= cap) {
      out.cut = true;
      break;
    }
    const name = path.basename(file.name);
    const source = pageSource(file);
    let opened = await openFile(file, { pdf, maxBytes });
    const take = opened.reason ? 1 : Math.min(opened.count, cap - out.read);
    let body = opened.bytes;
    if (!opened.reason && take < opened.count) {
      out.cut = true;
      try {
        body = await pdf.firstPages(opened.bytes, take);
      } catch {
        opened = { reason: 'damaged' };
      }
    }
    const pages = Array.from({ length: opened.reason ? 1 : take }, (_, i) => out.read + i + 1);
    pages.forEach((page, i) => {
      out.sources.push({ page, file: name, place: i + 1 });
      out.sourceOf.set(page, source);
    });
    if (opened.reason) out.unread.push({ page: pages[0], reason: opened.reason, source });
    else out.parts.push({ part: filePart(opened.type, name, body), pages });
    out.read += pages.length;
  }
  return out;
}

/** The user message for [parts] (readPages): each file after a label with its real page
 * numbers. One file that starts at page 1 needs no label, so that request stays the one
 * pipeline/jp/sheet_eval.py scores. */
function pageContent(parts) {
  const plain = parts.length === 1 && parts[0].pages[0] === 1;
  const label = (pages) => (pages.length === 1 ? `page ${pages[0]}`
    : `pages ${pages[0]} to ${pages[pages.length - 1]}`);
  return [
    { type: 'text', text: 'Extract this sheet as one lean file.' },
    ...parts.flatMap(({ part, pages }) => (plain ? [part]
      : [{ type: 'text', text: `The next file is ${label(pages)}.` }, part])),
  ];
}

/** The model's reply as a lean file: JSON, with a code fence around it allowed. */
function parseReply(text) {
  if (typeof text !== 'string') throw new ExtractError('malformed', 'the model sent no text');
  const fenced = text.trim().match(/^```(?:json)?\s*([\s\S]*?)\s*```$/);
  const body = fenced ? fenced[1] : text.trim();
  try {
    return JSON.parse(body);
  } catch (err) {
    throw new ExtractError('malformed', `the reply is not JSON (${err.message})`);
  }
}

/** Each sheet record takes its id from the material: one sheet is [sheetId], more are
 * [sheetId]-1, [sheetId]-2 and on, so a lesson id never comes from the model. */
function stampIds(doc, sheetId) {
  if (!doc || typeof doc !== 'object' || !Array.isArray(doc.sheets)) return doc;
  const sheets = doc.sheets;
  sheets.forEach((sheet, n) => {
    if (sheet && typeof sheet === 'object' && !Array.isArray(sheet)) {
      sheet.id = sheets.length === 1 ? sheetId : `${sheetId}-${n + 1}`;
    }
  });
  return doc;
}

function isObject(value) {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function objects(value) {
  return Array.isArray(value) ? value.filter(isObject) : [];
}

/** Gives each place in the reply [doc] its real page, before the checks. [sent] holds the
 * page numbers the model got. When it got one page, every place is on that page, whatever
 * number the model wrote. An unread entry keeps its number when a part or an unread entry of
 * the reply names the real page: the model then uses real numbers, so another number is
 * another page. Each part id and pair key then starts with its page number, so a
 * reread of another page never repeats it. A picture on a page that was not sent is dropped. */
function stampPages(doc, sent) {
  if (!isObject(doc)) return doc;
  const real = (page) => (sent.length === 1 ? sent[0] : page);
  const numbered = [...objects(doc.sheets).flatMap((sheet) => objects(sheet.parts)),
    ...objects(doc.unread)].some((place) => place.page === sent[0]);
  const named = (page, key) => (typeof key !== 'string' || !key.trim() || key.startsWith(`${page}-`)
    ? key : `${page}-${key}`);
  for (const sheet of objects(doc.sheets)) {
    const parts = new Map();
    for (const part of objects(sheet.parts)) {
      part.page = real(part.page);
      // A repeated id gets the first part's new id, so lean.errors() still refuses it.
      const first = parts.get(part.id);
      if (first) {
        part.id = first.id;
        continue;
      }
      parts.set(part.id, part);
      part.id = named(part.page, part.id);
      if (Array.isArray(part.pair)) part.pair = part.pair.map((key) => named(part.page, key));
    }
    for (const entry of ENTRY_FIELDS.flatMap((field) => objects(sheet[field]))) {
      const part = parts.get(entry.part);
      if (part) {
        entry.part = part.id;
        if (entry.pairKey !== undefined) entry.pairKey = named(part.page, entry.pairKey);
      }
      if (isObject(entry.picture)) {
        entry.picture.page = real(entry.picture.page);
        if (!sent.includes(entry.picture.page)) delete entry.picture;
      }
    }
  }
  if (!numbered) for (const page of objects(doc.unread)) page.page = real(page.page);
  return doc;
}

/** Joins the server's unread pages and the model's in [doc], in page order, and writes the
 * page sources. [pages] is what readPages gave. The server's entry wins. A list of the wrong
 * shape stays as it is, for lean.errors() to refuse. */
function stampUnread(doc, pages) {
  if (!isObject(doc)) return doc;
  const listed = doc.unread === undefined ? [] : doc.unread;
  if (Array.isArray(listed)) {
    const own = new Set(pages.unread.map((u) => u.page));
    const unread = [...pages.unread, ...listed.filter((u) => !(isObject(u) && own.has(u.page)))
      .map((u) => (isObject(u) ? {
        page: u.page,
        reason: modelReason(u.reason),
        source: pages.sourceOf.get(u.page),
      } : u))];
    if (unread.length) doc.unread = unread.sort((a, b) => (a && a.page) - (b && b.page));
    else delete doc.unread;
  }
  doc.pages = pages.sources;
  return doc;
}

/** The model's [reason] for an unread page. One that only the server may give, such as
 * `damaged`, reads as `unclear`, because the server did open the page. */
function modelReason(reason) {
  return lean.UNREAD_REASONS.includes(reason) && !MODEL_REASONS.includes(reason) ? 'unclear' : reason;
}

/** Why the reply [doc] names a page that the model never got. [sent] holds those it got. */
function unsentErrors(doc, sent, unread) {
  if (!isObject(doc)) return [];
  const own = new Set(unread.map((u) => u.page));
  return [
    ...objects(doc.sheets).flatMap((sheet) => objects(sheet.parts))
      .filter((part) => !sent.includes(part.page))
      .map((part) => `part ${part.id} names page ${part.page}, which the model did not get`),
    ...objects(doc.unread).filter((u) => !sent.includes(u.page) && !own.has(u.page))
      .map((u) => `'unread' names page ${u.page}, which the model did not get`),
  ];
}

/** True when the reply holds no item, example, pattern or table and lists no unread page. It
 * runs before lean.errors(), so a reply of the wrong shape gives false and fails there. */
function nothingFound(doc) {
  const none = (value) => value === undefined || (Array.isArray(value) && !value.length);
  return Boolean(doc) && Array.isArray(doc.sheets) && none(doc.unread)
    && doc.sheets.every((sheet) => isObject(sheet) && ENTRY_FIELDS.every((f) => none(sheet[f])));
}

/** The system message: the prompt (Task 16's prompt.md), then the lean contract as lean.py
 * writes it (PIN-2, PIN-13). */
function systemMessage(prompt) {
  return `${prompt.trim()}\n\n## The lean contract\n\n${lean.CONTRACT}\n`;
}

function readPromptFile(file = PROMPT_FILE) {
  try {
    const text = fs.readFileSync(file, 'utf8');
    return text.trim() ? text : null;
  } catch {
    return null;
  }
}

/** A model client on OpenRouter's chat endpoint. [httpPost] is fetch or a stub. */
function openRouterModel({ httpPost, key, url = config.PROVIDER_URL }) {
  return {
    async complete({ model, system, content, maxTokens }) {
      let res;
      try {
        res = await httpPost(url, {
          method: 'POST',
          headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            model,
            max_tokens: maxTokens,
            temperature: 0,
            response_format: { type: 'json_object' },
            messages: [
              { role: 'system', content: system },
              { role: 'user', content },
            ],
          }),
        });
      } catch (err) {
        throw new ExtractError('model', `the model call did not complete (${err.name})`);
      }
      if (!res.ok) throw new ExtractError('model', `the model call returned HTTP ${res.status}`);
      let reply;
      try {
        reply = await res.json();
      } catch {
        throw new ExtractError('model', 'the model call returned no JSON');
      }
      const message = reply && reply.choices && reply.choices[0] && reply.choices[0].message;
      if (!message || typeof message.content !== 'string') {
        const err = new ExtractError('malformed', 'the model reply holds no message text');
        // With no message at all the model gave no answer, so a reread gives the retake back.
        err.noAnswer = !message;
        throw err;
      }
      return { text: message.content, usage: reply.usage || null };
    },
  };
}

/** Marks the material failed with [failure], if it still exists. */
async function fail(ref, failure, extra = {}) {
  try {
    await ref.update({ status: STATUS.failed, failure, ...extra });
  } catch {
    // The learner deleted the material while it ran: nothing to mark.
  }
  return { status: STATUS.failed, failure };
}

/** Writes the stage the read is in, which the wait screen shows. Best effort. */
async function setReadStep(ref, readStep) {
  try {
    await ref.update({ readStep });
  } catch {
    // The progress is only shown: the read goes on without it.
  }
}

/** [promise], or a rejection once [ms] pass first. */
function withDeadline(promise, ms) {
  let timer;
  const late = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new ExtractError('model', 'the call ran past its deadline')), ms);
  });
  return Promise.race([promise, late]).finally(() => clearTimeout(timer));
}

/**
 * The count-only call: what the sheet prints, per sheet record, as the model counts it on
 * the same [parts] the extraction read: [{items, examples, tableRows}], in sheet order.
 * Adds 1 to `countChecks` on [usageRef] before the call, as the extraction counts itself.
 * Returns null, and never throws, when there is no count prompt, no time left in [left] ms,
 * no material at [ref], or no readable reply. lean.warnings() reads the counts.
 */
async function countPrinted({ db, ref, usageRef, model, cfg, parts, prompt, left }) {
  if (!prompt || !String(prompt).trim() || !(left > 0)) return null;
  try {
    const counted = await db.runTransaction(async (tx) => {
      const material = await tx.get(ref);
      if (!material.exists) return false;
      const usage = await tx.get(usageRef);
      const used = (usage.exists && Number(usage.data().countChecks)) || 0;
      tx.set(usageRef, { countChecks: used + 1 }, { merge: true });
      return true;
    });
    if (!counted) return null;
    const reply = await withDeadline(model.complete({
      model: cfg.EXTRACTOR_MODEL,
      system: String(prompt).trim(),
      content: [{ type: 'text', text: 'Count what this sheet prints.' }, ...parts],
      maxTokens: COUNT_MAX_TOKENS,
    }), left);
    const value = parseReply(reply.text);
    return value && Array.isArray(value.sheets) ? value.sheets : null;
  } catch {
    // The count check only adds warnings: the extraction stands without it.
    return null;
  }
}

/** Deletes the sheet's lean.json when its material no longer exists, so a material deleted
 * during the model call leaves no extracted text behind. Best effort. */
async function dropOrphanResult(ref, bucket, uid, sheetId) {
  try {
    if ((await ref.get()).exists) return;
    await bucket.file(resultPath(uid, sheetId)).delete({ ignoreNotFound: true });
  } catch {
    // A failed clean-up must not hide the extraction's own failure.
  }
}

/**
 * Extracts the sheet [sheetId] of the account [uid].
 *
 * deps: { db, bucket, model, pdf, now, prompt?, readPrompt?, countPrompt?, readCountPrompt?, config? }
 * - db: Firestore (doc(path), runTransaction(fn)), as the admin SDK gives it.
 * - bucket: the Storage bucket (getFiles({prefix}), file(name).save(data, opts),
 *   file(name).delete({ignoreNotFound})).
 * - model: { complete({model, system, content, maxTokens}) -> {text} }.
 * - pdf: { pageCount(bytes), firstPages(bytes, n) }, used only for a PDF.
 * - now: () => Date.
 * - prompt: the prompt text; else readPrompt() or prompt.md is read.
 * - countPrompt: the count-only call's prompt; else readCountPrompt() or count_prompt.md is
 *   read. With none, the count call is skipped.
 * - config: overrides for config.js values and for RUN_BUDGET_MS.
 *
 * Returns { status, failure?, cutPages?, warnings? }, or { status: 'skipped' } when the
 * material is not a sheet waiting to start.
 */
async function extractSheet({ uid, sheetId }, deps) {
  const cfg = { ...config, ...(deps.config || {}) };
  const { db, bucket, model, pdf } = deps;
  const now = deps.now || (() => new Date());
  const ref = db.doc(materialPath(uid, sheetId));

  const first = await ref.get();
  if (!first.exists || !waiting(first.data())) return { status: 'skipped' };

  const prompt = deps.prompt !== undefined ? deps.prompt
    : (deps.readPrompt || readPromptFile)();
  if (!prompt || !String(prompt).trim()) return fail(ref, 'no-prompt');

  const files = await pageFiles(bucket, uid, sheetId);
  if (!files.length) return fail(ref, 'no-pages');

  // Claim the sheet and count the extraction in one transaction, so a second
  // delivery of the trigger neither runs it twice nor counts it twice, and two
  // sheets at once never pass the cap together.
  const started = now();
  const usageRef = db.doc(usagePath(uid, started));
  const claim = await db.runTransaction(async (tx) => {
    const material = await tx.get(ref);
    if (!material.exists || !waiting(material.data())) return 'skipped';
    const usage = await tx.get(usageRef);
    const used = (usage.exists && Number(usage.data().extractions)) || 0;
    if (used >= cfg.MONTHLY_EXTRACTION_CAP) {
      tx.update(ref, { status: STATUS.failed, failure: 'cap' });
      return 'cap';
    }
    tx.set(usageRef, { extractions: used + 1 }, { merge: true });
    tx.update(ref, {
      status: STATUS.extracting,
      extractionStartedAt: started,
      readStep: READ_STEP.reading,
    });
    return 'claimed';
  });
  if (claim === 'skipped') return { status: 'skipped' };
  if (claim === 'cap') return { status: STATUS.failed, failure: 'cap' };

  let cutPages = null;
  try {
    const pages = await readPages(files, { pdf, cap: cfg.PAGE_CAP, maxBytes: cfg.MAX_PAGE_BYTES });
    if (pages.cut) {
      cutPages = { read: pages.read };
      await ref.update({ cutPages });
    }
    // With no page to send, the result is the unread list alone, and no model is called.
    let doc = { sheets: [] };
    const sent = pages.parts.flatMap((p) => p.pages);
    if (sent.length) {
      await setReadStep(ref, READ_STEP.finding);
      const reply = await model.complete({
        model: cfg.EXTRACTOR_MODEL,
        system: systemMessage(String(prompt)),
        content: pageContent(pages.parts),
        maxTokens: cfg.MAX_OUTPUT_TOKENS,
      });
      await setReadStep(ref, READ_STEP.building);
      doc = stampPages(stampIds(parseReply(reply.text), sheetId), sent);
    }
    stampUnread(doc, pages);
    if (nothingFound(doc)) {
      throw new ExtractError('empty', 'the model found nothing to learn on the sheet');
    }
    const found = [...lean.errors(doc), ...unsentErrors(doc, sent, pages.unread)];
    if (found.length) throw new ExtractError('invalid', found.slice(0, 5).join('; '));
    const countPrompt = deps.countPrompt !== undefined ? deps.countPrompt
      : (deps.readCountPrompt || (() => readPromptFile(COUNT_PROMPT_FILE)))();
    const counts = doc.sheets.length ? await countPrinted({
      db,
      ref,
      usageRef,
      model,
      cfg,
      parts: pages.parts.map((p) => p.part),
      prompt: countPrompt,
      left: (cfg.RUN_BUDGET_MS ?? RUN_BUDGET_MS) - (now() - started),
    }) : null;
    const warned = lean.warnings(doc, counts);
    await bucket.file(resultPath(uid, sheetId)).save(JSON.stringify(doc, null, 2), {
      contentType: 'application/json',
      resumable: false,
    });
    const done = { status: STATUS.review, extractedAt: now() };
    if (warned.length) done.warnings = warned;
    await ref.update(done);
    return { status: STATUS.review, ...(cutPages ? { cutPages } : {}), warnings: warned };
  } catch (err) {
    const failure = err instanceof ExtractError ? err.failure : 'model';
    const detail = err instanceof ExtractError ? err.message : 'the extraction stopped';
    const result = await fail(ref, failure, { failureDetail: detail });
    await dropOrphanResult(ref, bucket, uid, sheetId);
    return { ...result, ...(cutPages ? { cutPages } : {}) };
  }
}

module.exports = {
  COUNT_MAX_TOKENS,
  COUNT_PROMPT_FILE,
  ENTRY_FIELDS,
  ExtractError,
  MODEL_REASONS,
  PDF_TYPE,
  PROMPT_FILE,
  RESULT_FILE,
  RUN_BUDGET_MS,
  STATUS,
  IMAGE_TYPES,
  extractSheet,
  filePart,
  isObject,
  isSafeSegment,
  materialPath,
  monthKey,
  openFile,
  openRouterModel,
  pageContent,
  pageFiles,
  pageSource,
  pageType,
  parseReply,
  pictureType,
  readPages,
  readPromptFile,
  resultPath,
  retakesFolder,
  sheetFolder,
  stampPages,
  systemMessage,
  usagePath,
  withDeadline,
};
