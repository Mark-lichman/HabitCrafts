// The sheet_functions codebase: the sheet extraction, and the voice and
// picture triggers that later tasks add (plan
// 2026-12-16-sheet-upload-and-extraction, Task 2, D9, PIN-9).
//
// The provider key lives only in Secret Manager (OPENROUTER_API_KEY), never
// in the repo or the app. All extraction logic is in extract.js, which takes
// its clients as parameters.
//
// This file loads an explicit list of trigger modules, never a *.test.js
// file. voices.js (Task 6) and pictures.js (Task 7) export their own
// triggers, as `triggers` or as their exports, and each loads only once its
// file exists, so those tasks need no edit here. skills.js (plan
// 2026-12-26-two-trees-and-design-gaps, Task 2.1) exports the callable
// `sortSheetSkills` the same way, and reread.js (plan
// 2027-01-01-sheet-upload-flow, Task 1.4) the callable `rereadSheetPage`. A
// trigger module loads with no npm package: it reads firebase-functions only inside a `triggers` getter
// or function, so its test file runs with plain `node --test` (PIN-16).
//
// On a demo- project (the emulator suites in firebase/rules-tests) the
// codebase exports no trigger. A demo project reaches no real service, and
// the rules tests write sheet materials and status changes that a trigger
// would answer with writes of its own, racing their assertions.
'use strict';

const fs = require('node:fs');
const path = require('node:path');

const TRIGGER_MODULES = ['voices.js', 'pictures.js', 'skills.js', 'reread.js'];

function projectId() {
  if (process.env.GCLOUD_PROJECT) return process.env.GCLOUD_PROJECT;
  try {
    return JSON.parse(process.env.FIREBASE_CONFIG || '{}').projectId || '';
  } catch {
    return '';
  }
}

if (!projectId().startsWith('demo-')) {
  const { onDocumentCreated } = require('firebase-functions/v2/firestore');
  const logger = require('firebase-functions/logger');
  const { defineSecret } = require('firebase-functions/params');
  const admin = require('firebase-admin');
  const config = require('./config.js');
  const { extractSheet, openRouterModel } = require('./extract.js');

  if (!admin.apps.length) admin.initializeApp();
  const providerKey = defineSecret(config.PROVIDER_KEY_SECRET);

  // pdf-lib reads and cuts a PDF. It renders nothing: the model reads the
  // pages itself.
  const pdf = {
    async pageCount(bytes) {
      const { PDFDocument } = require('pdf-lib');
      const doc = await PDFDocument.load(bytes, { ignoreEncryption: true });
      return doc.getPageCount();
    },
    async firstPages(bytes, n) {
      const { PDFDocument } = require('pdf-lib');
      const src = await PDFDocument.load(bytes, { ignoreEncryption: true });
      const out = await PDFDocument.create();
      const pages = await out.copyPages(src, Array.from({ length: n }, (_, i) => i));
      pages.forEach((p) => out.addPage(p));
      return Buffer.from(await out.save());
    },
  };

  // Adding a `sheet` material, after its pages are uploaded, starts the
  // extraction. extract.js skips any other material.
  exports.extractSheet = onDocumentCreated(
    {
      document: 'users/{uid}/jp_materials/{sheetId}',
      region: 'us-central1',
      secrets: [providerKey],
      timeoutSeconds: 300,
      // PAGE_CAP files at MAX_PAGE_BYTES each (config.js) are held as base64,
      // then as a two-byte JSON body, then as UTF-8 bytes. That peak is above
      // 512MiB, and extract.test.js checks this setting against it.
      memory: '1GiB',
      maxInstances: 5,
    },
    async (event) => {
      const data = event.data && event.data.data();
      if (!data || data.kind !== 'sheet') return;
      const { uid, sheetId } = event.params;
      const result = await extractSheet({ uid, sheetId }, {
        db: admin.firestore(),
        bucket: admin.storage().bucket(),
        pdf,
        model: openRouterModel({
          key: providerKey.value(),
          // A stalled provider connection aborts after 240 s, inside the
          // function's timeout, and the sheet fails with `model`.
          httpPost: (url, init) => fetch(url, { ...init, signal: AbortSignal.timeout(240000) }),
        }),
      });
      // The result names the status and the failure code only: never the
      // key, the pages or the records.
      logger.info('extractSheet', { uid, sheetId, status: result.status, failure: result.failure });
    },
  );

  for (const name of TRIGGER_MODULES) {
    const file = path.join(__dirname, name);
    if (!fs.existsSync(file)) continue;
    const mod = require(file);
    Object.assign(exports, mod.triggers || mod);
  }
}
