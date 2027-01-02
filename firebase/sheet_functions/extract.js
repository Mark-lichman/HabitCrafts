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
//   on the material: the model read pages 1 to n, and the rest were cut.
// - Each extraction that starts adds 1 to `extractions` on
//   users/{uid}/jp_usage/{yyyy-mm}, which only the server writes. The count
//   comes before the pages are read, so a page that cannot be read still
//   counts. At MONTHLY_EXTRACTION_CAP the function stops before the count.
// - After the model's records pass lean.errors(), a second, count-only call
//   reads the same pages with the same model and count_prompt.md (plan
//   2026-12-19-navigation-and-journeys, Task 20). It adds 1 to `countChecks`
//   on the same usage document before it starts. Its counts reach
//   lean.warnings(), which names each gap in a warning that starts with
//   `count gap:` (lean.COUNT_GAP). The count call is best effort: a failed,
//   unreadable or late reply only drops the count gaps, never the sheet. It
//   must end within RUN_BUDGET_MS of the claim, inside the function timeout.
// - The material's `warnings`, when there are any, list what may give a try's
//   answer away and what the records may have missed.
// - A page is a PDF or an image of a type in IMAGE_TYPES, at most
//   MAX_PAGE_BYTES. An upload with a larger file among the files the page
//   cap surely reads (sureReads: in name order, up to PAGE_CAP files or the
//   first PDF) fails with `no-pages` before the count. A larger file after
//   that PDF that the page cap still reaches fails with `no-pages` after the
//   count, before its download. A file past the page cap is never sized or
//   read. A downloaded file over MAX_PAGE_BYTES also fails with `no-pages`.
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
 * and the files in a subfolder (voices, pictures) are not pages. */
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

/** The files that readPages surely reads under [cap], known before any download: each
 * picture is one page, and a PDF's page count is known only after its download. So the
 * list runs in name order until the cap or the first PDF, which it holds. A file past the
 * list may be read or not, so only readPages checks its size. */
function sureReads(files, cap) {
  const sure = [];
  for (const file of files) {
    if (sure.length >= cap) break;
    sure.push(file);
    if (pageType(file) === PDF_TYPE) break;
  }
  return sure;
}

/** The pages the model reads: no page past [cap], in file name order. Returns the parts to
 * send, the pages read, and `cut`: true when the upload holds a page past the cap. A file
 * that starts past the cap is never downloaded. A PDF that crosses the cap is cut with
 * pdf.firstPages(). A file listed over [maxBytes] is never downloaded, and a download over
 * [maxBytes] is never sent: each throws ExtractError no-pages. */
async function readPages(files, { pdf, cap, maxBytes = config.MAX_PAGE_BYTES }) {
  const parts = [];
  let read = 0;
  let cut = false;
  for (const file of files) {
    if (read >= cap) {
      cut = true;
      break;
    }
    const type = pageType(file);
    const name = path.basename(file.name);
    if (tooLarge(file, maxBytes)) throw new ExtractError('no-pages', 'a page file is too large');
    const [bytes] = await file.download();
    // The listing came before the claim, so the owner may have replaced the file since.
    if (bytes.length > maxBytes) throw new ExtractError('no-pages', 'a page file is too large');
    const room = cap - read;
    if (type === PDF_TYPE) {
      const count = await pdf.pageCount(bytes);
      if (count > room) cut = true;
      const take = Math.min(count, room);
      if (take < 1) continue;
      const body = take < count ? await pdf.firstPages(bytes, take) : bytes;
      parts.push({
        type: 'file',
        file: { filename: name, file_data: `data:${PDF_TYPE};base64,${Buffer.from(body).toString('base64')}` },
      });
      read += take;
    } else {
      parts.push({
        type: 'image_url',
        image_url: { url: `data:${type};base64,${Buffer.from(bytes).toString('base64')}` },
      });
      read += 1;
    }
  }
  return { parts, read, cut };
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

/** True when the reply holds no item, example, pattern or table and lists no unread page. It
 * runs before lean.errors(), so a reply of the wrong shape gives false and fails there. */
function nothingFound(doc) {
  const none = (value) => value === undefined || (Array.isArray(value) && !value.length);
  return Boolean(doc) && Array.isArray(doc.sheets) && none(doc.unread)
    && doc.sheets.every((sheet) => Boolean(sheet) && typeof sheet === 'object'
      && !Array.isArray(sheet)
      && ['items', 'examples', 'patterns', 'tables'].every((f) => none(sheet[f])));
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
        throw new ExtractError('malformed', 'the model reply holds no message text');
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
  // Only the files the page cap surely reads are sized here. readPages sizes the rest it
  // reaches, before their download, so a file past the cap is never sized.
  if (sureReads(files, cfg.PAGE_CAP).some((f) => tooLarge(f, cfg.MAX_PAGE_BYTES))) {
    return fail(ref, 'no-pages', { failureDetail: 'a page file is too large' });
  }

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
    tx.update(ref, { status: STATUS.extracting, extractionStartedAt: started });
    return 'claimed';
  });
  if (claim === 'skipped') return { status: 'skipped' };
  if (claim === 'cap') return { status: STATUS.failed, failure: 'cap' };

  let cutPages = null;
  try {
    let pages;
    try {
      pages = await readPages(files, { pdf, cap: cfg.PAGE_CAP, maxBytes: cfg.MAX_PAGE_BYTES });
    } catch (err) {
      if (err instanceof ExtractError) throw err;
      throw new ExtractError('no-pages', 'a page file could not be read');
    }
    if (!pages.read) throw new ExtractError('no-pages', 'the upload holds no readable page');
    if (pages.cut) {
      cutPages = { read: pages.read };
      await ref.update({ cutPages });
    }
    const content = [
      { type: 'text', text: 'Extract this sheet as one lean file.' },
      ...pages.parts,
    ];
    const reply = await model.complete({
      model: cfg.EXTRACTOR_MODEL,
      system: systemMessage(String(prompt)),
      content,
      maxTokens: cfg.MAX_OUTPUT_TOKENS,
    });
    const doc = stampIds(parseReply(reply.text), sheetId);
    if (nothingFound(doc)) {
      throw new ExtractError('empty', 'the model found nothing to learn on the sheet');
    }
    const found = lean.errors(doc);
    if (found.length) throw new ExtractError('invalid', found.slice(0, 5).join('; '));
    const countPrompt = deps.countPrompt !== undefined ? deps.countPrompt
      : (deps.readCountPrompt || (() => readPromptFile(COUNT_PROMPT_FILE)))();
    const counts = await countPrinted({
      db,
      ref,
      usageRef,
      model,
      cfg,
      parts: pages.parts,
      prompt: countPrompt,
      left: (cfg.RUN_BUDGET_MS ?? RUN_BUDGET_MS) - (now() - started),
    });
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
  ExtractError,
  PDF_TYPE,
  PROMPT_FILE,
  RESULT_FILE,
  RUN_BUDGET_MS,
  STATUS,
  IMAGE_TYPES,
  extractSheet,
  materialPath,
  monthKey,
  openRouterModel,
  pageFiles,
  parseReply,
  readPages,
  readPromptFile,
  resultPath,
  sureReads,
  systemMessage,
  usagePath,
};
