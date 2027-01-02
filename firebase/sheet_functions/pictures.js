// Sheet pictures: after Looks right, crop each kept item's picture from the sheet's own
// page and cache it per item under the sheet (plan 2026-12-16-sheet-upload-and-extraction,
// Task 7, D5, PIN-5, End state 7).
//
// The contract the app reads:
// - The trigger is the material users/{uid}/jp_materials/{id} of kind `sheet` moving to
//   `status: ready`, which the app writes at Looks right after it writes the kept records
//   to users/{uid}/sheets/{id}/lean.json.
// - Each kept item with a `picture` ({page, box}, lean.py) gets one crop of that box from
//   that page, cached at users/{uid}/sheets/{id}/pictures/{record id}/{item index}.{ext}:
//   the sheet record's id and the item's place in that record's `items`, from 0.
// - An item with no `picture`, or whose crop fails, gets no file, so it keeps plan 1's
//   text tries.
// - Each crop adds 1 to `crops` on users/{uid}/jp_usage/{yyyy-mm}, which only the server
//   writes. A crop that the cropper returns counts, even if its save then fails.
// - The material records `picturesStartedAt` when the run claims the sheet, so a second
//   delivery of the trigger neither crops nor counts twice, then `picturesDoneAt` and
//   `pictureCount` (the files cached).
// - A page's picture comes from the file and place that the records' page sources (`pages`)
//   name (plan 2027-01-01-sheet-upload-flow, PIN-31): a page file of the sheet, or a retake
//   as `retakes/` and its base name. A retake that no source names is never used. An unread
//   page is never downloaded.
// - Records with no page sources number their pages by a walk: the sheet's page files in name
//   order, a picture as one page and a PDF as its pages. No page past PAGE_CAP is read,
//   because the model never read it. A sheet crops at most MAX_CROPS_PER_SHEET pictures. The
//   items past it keep their text tries.
// - If the material is deleted while the run goes, the run stops counting and deletes the
//   crops it wrote, so a deleted account or sheet leaves none of them. Any other failure
//   keeps the crops it counted.
//
// The page renderer and the cropper are clients passed in, as extract.js takes its
// clients, so pictures.test.js runs with plain `node --test` and fakes (PIN-16). The real
// clients (pdfLibRenderer, pdfLibCropper) use pdf-lib, the codebase's one PDF package, and
// load it only when called. They crop with the PDF crop box, with no raster step: a crop
// is a one-page PDF that shows only the picture's box (the crop method is the
// implementer's choice under the plan's mechanism latitude). The `triggers` getter reads
// firebase-functions only when index.js asks for it.
'use strict';

const path = require('node:path');

const config = require('./config.js');
const {
  PDF_TYPE,
  STATUS,
  isSafeSegment,
  materialPath,
  pageFiles,
  pageType,
  resultPath,
  retakesFolder,
  sheetFolder,
  usagePath,
} = require('./extract.js');

const PICTURES_FOLDER = 'pictures';

// The most pictures one sheet crops. An owner can rewrite lean.json before Looks right,
// so this bounds the crops, and the usage, that one sheet can cause.
const MAX_CROPS_PER_SHEET = 100;

/** The folder of a sheet's cached pictures. */
function picturesFolder(uid, sheetId) {
  return `users/${uid}/sheets/${sheetId}/${PICTURES_FOLDER}/`;
}

/** The cached picture of the item at [index] in the sheet record [recordId]. */
function picturePath(uid, sheetId, recordId, index, ext) {
  return `${picturesFolder(uid, sheetId)}${recordId}/${index}.${ext}`;
}

/** True when the material moved into `ready` with this change: [before] is the material
 * before the write, [after] after it. */
function becameReady(before, after) {
  return Boolean(after)
    && after.kind === 'sheet'
    && after.status === STATUS.ready
    && (!before || before.status !== STATUS.ready);
}

/** The item's picture place as {page, box}, or null when it has none or it is not
 * {page: a whole number from 1, box: [left, top, right, bottom] as fractions of the page,
 * left before right and top before bottom}, the shape lean.py checks. */
function pictureOf(item) {
  const picture = item && typeof item === 'object' ? item.picture : null;
  if (!picture || typeof picture !== 'object') return null;
  const { page, box } = picture;
  if (!Number.isInteger(page) || page < 1) return null;
  if (!Array.isArray(box) || box.length !== 4) return null;
  if (!box.every((v) => typeof v === 'number' && Number.isFinite(v) && v >= 0 && v <= 1)) {
    return null;
  }
  const [left, top, right, bottom] = box;
  if (!(left < right && top < bottom)) return null;
  return { page, box: [left, top, right, bottom] };
}

/** Each kept item that has a picture, in record then item order:
 * {recordId, index, page, box}. A record whose id is not a usable path segment is skipped. */
function wantedPictures(doc) {
  const wanted = [];
  const sheets = doc && Array.isArray(doc.sheets) ? doc.sheets : [];
  for (const sheet of sheets) {
    if (!sheet || typeof sheet !== 'object' || !isSafeSegment(sheet.id)) continue;
    const items = Array.isArray(sheet.items) ? sheet.items : [];
    items.forEach((item, index) => {
      const picture = pictureOf(item);
      if (picture) wanted.push({ recordId: sheet.id, index, ...picture });
    });
  }
  return wanted;
}

/** The pages that [doc] lists as unread. */
function unreadPages(doc) {
  const unread = doc && Array.isArray(doc.unread) ? doc.unread : [];
  return new Set(unread.map((u) => u && u.page));
}

/** The stored files that the page sources may name, each under its name there: a page file by
 * its base name, and a retake as `retakes/` and its base name. The retakes are listed only
 * when a source names one. */
async function namedFiles(bucket, uid, sheetId, sources) {
  const files = new Map();
  for (const file of await pageFiles(bucket, uid, sheetId)) files.set(path.basename(file.name), file);
  const folder = retakesFolder(uid, sheetId);
  const start = folder.slice(sheetFolder(uid, sheetId).length);
  if (sources.some((s) => s && typeof s.file === 'string' && s.file.startsWith(start))) {
    const [retakes] = await bucket.getFiles({ prefix: folder });
    for (const file of retakes) {
      const base = file.name.slice(folder.length);
      if (isSafeSegment(base) && pageType(file) !== null) files.set(`${start}${base}`, file);
    }
  }
  return files;
}

/**
 * The [needed] pages where the lean file's page sources [sources] place them. [files] is what
 * namedFiles gave. Returns what locatePages returns. Each named file is downloaded once, and
 * one that is missing, is over [maxBytes] or does not open costs only its own pages.
 *
 * An owner can rewrite lean.json, so only the first source of a page that names a stored
 * file counts. That bounds the downloads to one per needed page.
 */
async function locateSources(files, sources, { needed, maxBytes, renderer }) {
  const byFile = new Map();
  const placed = new Set();
  for (const source of sources) {
    if (!source || !needed.has(source.page) || !files.has(source.file)
      || placed.has(source.page)) continue;
    placed.add(source.page);
    byFile.set(source.file, [...(byFile.get(source.file) || []), source]);
  }
  const pages = new Map();
  for (const [name, named] of byFile) {
    const file = files.get(name);
    if (Number(file.metadata && file.metadata.size) > maxBytes) continue;
    try {
      const [bytes] = await file.download();
      if (bytes.length > maxBytes) continue;
      const type = pageType(file);
      const count = type === PDF_TYPE ? await renderer.pageCount(bytes) : 1;
      for (const { page, place } of named) {
        if (Number.isInteger(place) && place >= 1 && place <= count) {
          pages.set(page, { bytes, type, index: place - 1 });
        }
      }
    } catch {
      // The pages of this file keep their text tries.
    }
  }
  return pages;
}

/**
 * The pages of a lean file with no page sources, as the extraction numbered them, from 1, up
 * to the last page in
 * [needed] and never past [cap]. Returns a map of page number to {bytes, type, index}: the
 * file's bytes and type, and the page's place in that file, from 0. A file is downloaded
 * only while a needed page may lie in it, and a file over [maxBytes] is never downloaded:
 * its pages are left out.
 */
async function locatePages(files, { needed, cap, maxBytes, renderer }) {
  const pages = new Map();
  const last = Math.min(cap, Math.max(0, ...needed));
  let next = 1;
  for (const file of files) {
    if (next > last) break;
    const type = pageType(file);
    if (Number(file.metadata && file.metadata.size) > maxBytes) {
      // Its page count is unknown, so later pages cannot be placed.
      break;
    }
    const [bytes] = await file.download();
    if (bytes.length > maxBytes) break;
    const count = type === PDF_TYPE ? await renderer.pageCount(bytes) : 1;
    for (let index = 0; index < count && next <= last; index += 1, next += 1) {
      if (needed.has(next)) pages.set(next, { bytes, type, index });
    }
  }
  return pages;
}

/** Counts one crop on the usage document, if the material still exists. Returns false
 * when the material is gone, and then counts nothing. */
async function countCrop(db, ref, usageRef) {
  return db.runTransaction(async (tx) => {
    const material = await tx.get(ref);
    if (!material.exists) return false;
    const usage = await tx.get(usageRef);
    const used = (usage.exists && Number(usage.data().crops)) || 0;
    tx.set(usageRef, { crops: used + 1 }, { merge: true });
    return true;
  });
}

/** Deletes the crops in [written]. Best effort. */
async function dropCrops(bucket, written) {
  for (const name of written) {
    try {
      await bucket.file(name).delete({ ignoreNotFound: true });
    } catch {
      // A failed clean-up must not hide why the run stopped.
    }
  }
}

/**
 * Crops and caches the pictures of the sheet [sheetId] of the account [uid].
 *
 * deps: { db, bucket, renderer, cropper, now?, config?, maxCrops? }
 * - db: Firestore (doc(path), runTransaction(fn)), as the admin SDK gives it.
 * - bucket: the Storage bucket (getFiles({prefix}), file(name).download(),
 *   file(name).save(data, opts), file(name).delete({ignoreNotFound})).
 * - renderer: { pageCount(pdfBytes), render({bytes, type, index}) -> page }: the page at
 *   [index] of a page file. A picture file has one page, at index 0.
 * - cropper: { crop(page, box) -> {bytes, contentType, ext} }: the [box] of the page, as
 *   fractions [left, top, right, bottom] from the page's top left.
 * - now: () => Date.
 *
 * Returns { status: 'done', cropped, failed, skipped }, { status: 'skipped' } when the
 * material is not a ready sheet or another run claimed it, or { status: 'gone' } when the
 * material was deleted during the run. If the final material update fails while the
 * material still exists, it throws that error and keeps the crops it cached.
 */
async function cropPictures({ uid, sheetId }, deps) {
  const cfg = { ...config, ...(deps.config || {}) };
  const maxCrops = deps.maxCrops || MAX_CROPS_PER_SHEET;
  const { db, bucket, renderer, cropper } = deps;
  const now = deps.now || (() => new Date());
  const ref = db.doc(materialPath(uid, sheetId));

  const claim = await db.runTransaction(async (tx) => {
    const material = await tx.get(ref);
    if (!material.exists) return false;
    const data = material.data();
    if (data.kind !== 'sheet' || data.status !== STATUS.ready || data.picturesStartedAt) {
      return false;
    }
    tx.update(ref, { picturesStartedAt: now() });
    return true;
  });
  if (!claim) return { status: 'skipped' };

  let doc;
  try {
    const [bytes] = await bucket.file(resultPath(uid, sheetId)).download();
    doc = JSON.parse(Buffer.from(bytes).toString('utf8'));
  } catch {
    doc = null;
  }
  const all = wantedPictures(doc).filter((w) => w.page <= cfg.PAGE_CAP);
  const wanted = all.slice(0, maxCrops);
  const skipped = all.length - wanted.length;

  const written = [];
  let failed = 0;
  if (wanted.length) {
    const unread = unreadPages(doc);
    const needed = new Set(wanted.map((w) => w.page).filter((page) => !unread.has(page)));
    const opts = { needed, cap: cfg.PAGE_CAP, maxBytes: cfg.MAX_PAGE_BYTES, renderer };
    const sources = Array.isArray(doc.pages) && doc.pages.length ? doc.pages : null;
    const files = sources ? await namedFiles(bucket, uid, sheetId, sources)
      : await pageFiles(bucket, uid, sheetId);
    let pages;
    try {
      pages = sources ? await locateSources(files, sources, opts) : await locatePages(files, opts);
    } catch {
      pages = new Map();
    }
    const rendered = new Map();
    for (const want of wanted) {
      const source = pages.get(want.page);
      if (!source) {
        failed += 1;
        continue;
      }
      let crop;
      try {
        if (!rendered.has(want.page)) rendered.set(want.page, await renderer.render(source));
        crop = await cropper.crop(rendered.get(want.page), want.box);
      } catch {
        // A page that cannot be rendered or cropped leaves the item its text tries.
        rendered.delete(want.page);
        failed += 1;
        continue;
      }
      // The crop is done, so it counts before its save. A material deleted by now
      // stops the run before the count.
      const counted = await countCrop(db, ref, db.doc(usagePath(uid, now())));
      if (!counted) {
        await dropCrops(bucket, written);
        return { status: 'gone' };
      }
      const name = picturePath(uid, sheetId, want.recordId, want.index, crop.ext);
      try {
        await bucket.file(name).save(crop.bytes, { contentType: crop.contentType, resumable: false });
        written.push(name);
      } catch {
        failed += 1;
      }
    }
  }

  try {
    await ref.update({ picturesDoneAt: now(), pictureCount: written.length });
  } catch (err) {
    // Only a deleted material drops the crops, as countCrop decides. Any other failure
    // keeps the counted crops and throws.
    const material = await ref.get();
    if (material.exists) throw err;
    // The learner deleted the sheet, or the account, while it ran: leave no crop behind.
    await dropCrops(bucket, written);
    return { status: 'gone' };
  }
  return { status: 'done', cropped: written.length, failed, skipped };
}

// ---- the real clients (pdf-lib) ---------------------------------------------

/** The PDF rectangle, in the page's own unrotated points, of a [box] given as fractions
 * of the page as it shows: [base] is the page's crop box {x, y, width, height} and
 * [rotation] its /Rotate angle in degrees. The model reads the page as it shows, rotated,
 * with y down. PDF space runs with y up. */
function pdfRect(box, base, rotation) {
  const [left, top, right, bottom] = box;
  const r = ((Math.round(rotation / 90) * 90) % 360 + 360) % 360;
  const point = (u, v) => {
    if (r === 90) return [base.x + v * base.width, base.y + u * base.height];
    if (r === 180) return [base.x + (1 - u) * base.width, base.y + v * base.height];
    if (r === 270) return [base.x + (1 - v) * base.width, base.y + (1 - u) * base.height];
    return [base.x + u * base.width, base.y + (1 - v) * base.height];
  };
  const [x1, y1] = point(left, top);
  const [x2, y2] = point(right, bottom);
  return {
    x: Math.min(x1, x2),
    y: Math.min(y1, y2),
    width: Math.abs(x2 - x1),
    height: Math.abs(y2 - y1),
  };
}

/** The renderer on pdf-lib: a page becomes a one-page PDF of that page alone. A JPEG or
 * PNG picture becomes a page of its own size. Any other picture type throws, so its items
 * keep their text tries. */
function pdfLibRenderer(load = () => require('pdf-lib')) {
  return {
    async pageCount(bytes) {
      const { PDFDocument } = load();
      const doc = await PDFDocument.load(bytes, { ignoreEncryption: true });
      return doc.getPageCount();
    },
    async render({ bytes, type, index }) {
      const { PDFDocument } = load();
      const out = await PDFDocument.create();
      if (type === PDF_TYPE) {
        const src = await PDFDocument.load(bytes, { ignoreEncryption: true });
        const [page] = await out.copyPages(src, [index]);
        out.addPage(page);
      } else if (type === 'image/jpeg' || type === 'image/png') {
        const image = type === 'image/jpeg' ? await out.embedJpg(bytes) : await out.embedPng(bytes);
        const page = out.addPage([image.width, image.height]);
        page.drawImage(image, { x: 0, y: 0, width: image.width, height: image.height });
      } else {
        throw new Error(`no renderer for ${type}`);
      }
      return { pdf: await out.save() };
    },
  };
}

/** The cropper on pdf-lib: sets the page's crop box and media box to the picture's box,
 * so the one-page PDF shows only the picture. */
function pdfLibCropper(load = () => require('pdf-lib')) {
  return {
    async crop(rendered, box) {
      const { PDFDocument } = load();
      const doc = await PDFDocument.load(rendered.pdf, { ignoreEncryption: true });
      const page = doc.getPage(0);
      const rect = pdfRect(box, page.getCropBox(), page.getRotation().angle);
      page.setMediaBox(rect.x, rect.y, rect.width, rect.height);
      page.setCropBox(rect.x, rect.y, rect.width, rect.height);
      return { bytes: Buffer.from(await doc.save()), contentType: PDF_TYPE, ext: 'pdf' };
    },
  };
}

// ---- the trigger ------------------------------------------------------------

let cachedTriggers = null;

/** The Cloud Functions triggers, built on first read, so this file loads with no npm
 * package (index.js reads `triggers`; the tests never do). */
function buildTriggers() {
  const { onDocumentUpdated } = require('firebase-functions/v2/firestore');
  const logger = require('firebase-functions/logger');
  const admin = require('firebase-admin');
  if (!admin.apps.length) admin.initializeApp();

  return {
    cropSheetPictures: onDocumentUpdated(
      {
        document: 'users/{uid}/jp_materials/{sheetId}',
        region: 'us-central1',
        timeoutSeconds: 300,
        memory: '1GiB',
        maxInstances: 5,
      },
      async (event) => {
        const before = event.data && event.data.before && event.data.before.data();
        const after = event.data && event.data.after && event.data.after.data();
        if (!becameReady(before, after)) return;
        const { uid, sheetId } = event.params;
        const result = await cropPictures({ uid, sheetId }, {
          db: admin.firestore(),
          bucket: admin.storage().bucket(),
          renderer: pdfLibRenderer(),
          cropper: pdfLibCropper(),
        });
        // Counts only: never the records or the pictures.
        logger.info('cropSheetPictures', { uid, sheetId, ...result });
      },
    ),
  };
}

module.exports = {
  MAX_CROPS_PER_SHEET,
  PICTURES_FOLDER,
  becameReady,
  cropPictures,
  locatePages,
  pdfLibCropper,
  pdfLibRenderer,
  pdfRect,
  pictureOf,
  picturePath,
  picturesFolder,
  wantedPictures,
};

Object.defineProperty(module.exports, 'triggers', {
  enumerable: false,
  get() {
    if (!cachedTriggers) cachedTriggers = buildTriggers();
    return cachedTriggers;
  },
});
