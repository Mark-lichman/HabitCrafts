// Rules for an uploaded study sheet and the usage count (plan 2026-12-16-sheet-upload-and-
// extraction, Task 1, D8, PIN-8, End state 1).
//
// A sheet's files sit in Storage under users/{uid}/sheets/{id}/, and its job state sits on the
// material document users/{uid}/jp_materials/{id} with kind `sheet`. Only the owner reads or
// writes either one. The material's `status` moves through `extracting`, `review` and `failed`,
// which the extraction function writes with the admin SDK, and `ready`, which the app writes at
// Looks right. So the owner may change a sheet's status only from `review` to `ready`, and may
// create a sheet only with no status or `extracting`. The usage count users/{uid}/jp_usage/{month}
// is written by the server alone: the owner reads it, and no client writes it. Runs on the
// Storage and Firestore emulators under `firebase emulators:exec` (see package.json). Every test
// uses its own uids. The account-delete half of End state 1 is in delete_cascade.test.js.
'use strict';

const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { randomUUID } = require('node:crypto');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  collection,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
} = require('firebase/firestore');

const PROJECT_ID = process.env.GCLOUD_PROJECT || 'demo-habitcrafts';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
    },
    storage: {
      rules: fs.readFileSync(path.join(__dirname, '..', 'storage.rules'), 'utf8'),
    },
  });
});

after(async () => {
  if (env) await env.cleanup();
});

/** A fresh uid, so no two tests share a document or a folder. */
function newUid(name) {
  return `${name}-${randomUUID()}`;
}

function realUser(uid) {
  return env.authenticatedContext(uid, { firebase: { sign_in_provider: 'password' } });
}

function anonymousUser(uid) {
  return env.authenticatedContext(uid, { firebase: { sign_in_provider: 'anonymous' } });
}

function signedOut() {
  return env.unauthenticatedContext();
}

/** A Firestore document written past the rules, as the extraction function writes it. */
async function seedDoc(docPath, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), docPath), data);
  });
}

async function readDoc(docPath) {
  let data;
  await env.withSecurityRulesDisabled(async (ctx) => {
    data = (await getDoc(doc(ctx.firestore(), docPath))).data();
  });
  return data;
}

/** A Storage file written past the rules. */
async function seedFile(filePath, text = '{}') {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.storage().ref(filePath).putString(text);
  });
}

/** The account, as sign-up leaves it: the users/{uid} profile. */
async function seedAccount(uid) {
  await seedDoc(`users/${uid}`, { uid, display_name: 'Learner' });
}

/** A sheet material as the app adds it at upload, before the function runs. */
function newSheet() {
  return { kind: 'sheet', addedAt: new Date('2026-12-19T09:00:00Z') };
}

function sheetWith(status, extra = {}) {
  return { ...newSheet(), status, ...extra };
}

function sheetRef(db, uid, id = 'sheet-1') {
  return doc(db, 'users', uid, 'jp_materials', id);
}

// ---- Storage: users/{uid}/sheets/ ----------------------------------------------------------

test('sheets in Storage: the owner uploads, reads, lists and deletes their own sheet files', async () => {
  const uid = newUid('alice');
  const storage = realUser(uid).storage();
  await assertSucceeds(storage.ref(`users/${uid}/sheets/s1/page-1.pdf`).putString('%PDF'));
  await assertSucceeds(storage.ref(`users/${uid}/sheets/s1/page-1.pdf`).getMetadata());
  await assertSucceeds(storage.ref(`users/${uid}/sheets/s1`).listAll());
  await seedFile(`users/${uid}/sheets/s1/lean.json`, '{"sheets": []}');
  await assertSucceeds(storage.ref(`users/${uid}/sheets/s1/lean.json`).getMetadata());
  await assertSucceeds(storage.ref(`users/${uid}/sheets/s1/page-1.pdf`).delete());
});

test('sheets in Storage: another account, an anonymous user and a signed-out client get nothing', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedFile(`users/${uid}/sheets/s1/page-1.pdf`, '%PDF');
  await seedFile(`users/${uid}/sheets/s1/lean.json`, '{"sheets": []}');
  for (const ctx of [realUser(other), anonymousUser(uid), signedOut()]) {
    const storage = ctx.storage();
    await assertFails(storage.ref(`users/${uid}/sheets/s1/page-1.pdf`).getMetadata());
    await assertFails(storage.ref(`users/${uid}/sheets/s1/lean.json`).getMetadata());
    await assertFails(storage.ref(`users/${uid}/sheets/s1`).listAll());
    await assertFails(storage.ref(`users/${uid}/sheets/s2/page-1.pdf`).putString('%PDF'));
    await assertFails(storage.ref(`users/${uid}/sheets/s1/page-1.pdf`).delete());
  }
});

// ---- Firestore: the sheet material ---------------------------------------------------------

test('sheet material: the owner adds, reads, lists and deletes their own', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  const db = realUser(uid).firestore();
  await assertSucceeds(setDoc(sheetRef(db, uid), newSheet()));
  await assertSucceeds(setDoc(sheetRef(db, uid, 'sheet-2'), sheetWith('extracting')));
  await assertSucceeds(getDoc(sheetRef(db, uid)));
  await assertSucceeds(getDocs(collection(db, 'users', uid, 'jp_materials')));
  await assertSucceeds(deleteDoc(sheetRef(db, uid)));
});

test('sheet material: another account, an anonymous user and a signed-out client get nothing', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedAccount(uid);
  await seedAccount(other);
  await seedDoc(`users/${uid}/jp_materials/sheet-1`, sheetWith('review'));
  for (const ctx of [realUser(other), anonymousUser(uid), signedOut()]) {
    const db = ctx.firestore();
    await assertFails(getDoc(sheetRef(db, uid)));
    await assertFails(getDocs(collection(db, 'users', uid, 'jp_materials')));
    await assertFails(setDoc(sheetRef(db, uid, 'sheet-2'), newSheet()));
    await assertFails(updateDoc(sheetRef(db, uid), { status: 'ready' }));
    await assertFails(deleteDoc(sheetRef(db, uid)));
  }
  assert.equal((await readDoc(`users/${uid}/jp_materials/sheet-1`)).status, 'review');
});

test('sheet material: nothing without a users/{uid} profile or after account delete', async () => {
  const uid = newUid('alice');
  await assertFails(setDoc(sheetRef(realUser(uid).firestore(), uid), newSheet()));
  await seedAccount(uid);
  await seedDoc(`users/${uid}/jp_materials/sheet-1`, sheetWith('review'));
  await seedDoc(`deleted_accounts/${uid}`, { at: 1 });
  const db = realUser(uid).firestore();
  await assertFails(getDoc(sheetRef(db, uid)));
  await assertFails(updateDoc(sheetRef(db, uid), { status: 'ready' }));
});

test('sheet material: the owner changes status from review to ready (Looks right)', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  await seedDoc(`users/${uid}/jp_materials/sheet-1`, sheetWith('review'));
  const db = realUser(uid).firestore();
  await assertSucceeds(updateDoc(sheetRef(db, uid), { status: 'ready' }));
  assert.equal((await readDoc(`users/${uid}/jp_materials/sheet-1`)).status, 'ready');
});

test('sheet material: the owner changes status by no other step', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  const db = realUser(uid).firestore();
  const statuses = ['extracting', 'review', 'failed', 'ready'];
  for (const from of statuses) {
    for (const to of [...statuses, 'done']) {
      if (from === to || (from === 'review' && to === 'ready')) continue;
      const id = `sheet-${from}-${to}`;
      await seedDoc(`users/${uid}/jp_materials/${id}`, sheetWith(from));
      await assertFails(updateDoc(sheetRef(db, uid, id), { status: to }));
      await assertFails(setDoc(sheetRef(db, uid, id), sheetWith(to)));
      assert.equal((await readDoc(`users/${uid}/jp_materials/${id}`)).status, from, `${from} -> ${to}`);
    }
  }
  // Removing the status is a change too.
  await seedDoc(`users/${uid}/jp_materials/sheet-drop`, sheetWith('review'));
  await assertFails(setDoc(sheetRef(db, uid, 'sheet-drop'), newSheet()));
});

test('sheet material: the owner creates a sheet with no status or extracting, never past review', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  const db = realUser(uid).firestore();
  await assertSucceeds(setDoc(sheetRef(db, uid, 'a'), newSheet()));
  await assertSucceeds(setDoc(sheetRef(db, uid, 'b'), sheetWith('extracting')));
  for (const status of ['review', 'ready', 'failed']) {
    await assertFails(setDoc(sheetRef(db, uid, `c-${status}`), sheetWith(status)));
  }
});

test('sheet material: the owner turns no other material into a sheet, nor a sheet into another kind', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  await seedDoc(`users/${uid}/jp_materials/starter`, { kind: 'starter', addedAt: 1 });
  await seedDoc(`users/${uid}/jp_materials/sheet-1`, sheetWith('review'));
  const db = realUser(uid).firestore();
  await assertFails(
    setDoc(doc(db, 'users', uid, 'jp_materials', 'starter'), sheetWith('ready')));
  await assertFails(updateDoc(sheetRef(db, uid), { kind: 'sample', status: 'ready' }));
  await assertFails(updateDoc(sheetRef(db, uid), { kind: 'sample' }));
});

test('sheet material: the owner edits other fields while the status stays', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  await seedDoc(`users/${uid}/jp_materials/sheet-1`, sheetWith('ready'));
  await seedDoc(`users/${uid}/jp_materials/sheet-2`, sheetWith('extracting'));
  const db = realUser(uid).firestore();
  // Goal links after Looks right (D4), and a field the server never wrote.
  await assertSucceeds(updateDoc(sheetRef(db, uid), { goalIds: ['big-coffee'] }));
  await assertSucceeds(updateDoc(sheetRef(db, uid, 'sheet-2'), { title: 'Lesson 30' }));
});

test('starter and sample materials keep their open owner rule', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  const db = realUser(uid).firestore();
  const starter = doc(db, 'users', uid, 'jp_materials', 'starter');
  await assertSucceeds(setDoc(starter, { kind: 'starter', addedAt: 1 }));
  await assertSucceeds(setDoc(starter, { kind: 'starter', addedAt: 2, status: 'anything' }));
  await assertSucceeds(
    setDoc(doc(db, 'users', uid, 'jp_materials', 'sample-mari-l30'),
      { kind: 'sample', sampleId: 'mari-l30', addedAt: 1 }));
  await assertSucceeds(deleteDoc(starter));
});

// ---- Firestore: the usage count ------------------------------------------------------------

test('jp_usage: the owner reads and lists their usage count (PIN-8)', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  await seedDoc(`users/${uid}/jp_usage/2026-12`, { extractions: 2, voices: 10, crops: 3 });
  const db = realUser(uid).firestore();
  await assertSucceeds(getDoc(doc(db, 'users', uid, 'jp_usage', '2026-12')));
  await assertSucceeds(getDocs(collection(db, 'users', uid, 'jp_usage')));
});

test('jp_usage: no client writes a usage count, the owner included (PIN-8)', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedAccount(uid);
  await seedAccount(other);
  await seedDoc(`users/${uid}/jp_usage/2026-12`, { extractions: 2 });
  const owner = realUser(uid).firestore();
  await assertFails(setDoc(doc(owner, 'users', uid, 'jp_usage', '2026-12'), { extractions: 0 }));
  await assertFails(updateDoc(doc(owner, 'users', uid, 'jp_usage', '2026-12'), { extractions: 0 }));
  await assertFails(deleteDoc(doc(owner, 'users', uid, 'jp_usage', '2026-12')));
  await assertFails(setDoc(doc(owner, 'users', uid, 'jp_usage', '2027-01'), { extractions: 0 }));
  for (const ctx of [realUser(other), anonymousUser(uid), signedOut()]) {
    const db = ctx.firestore();
    await assertFails(getDoc(doc(db, 'users', uid, 'jp_usage', '2026-12')));
    await assertFails(getDocs(collection(db, 'users', uid, 'jp_usage')));
    await assertFails(setDoc(doc(db, 'users', uid, 'jp_usage', '2026-12'), { extractions: 0 }));
  }
  assert.equal((await readDoc(`users/${uid}/jp_usage/2026-12`)).extractions, 2);
});

test('jp_usage: nothing after account delete (PIN-8)', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  await seedDoc(`users/${uid}/jp_usage/2026-12`, { extractions: 2 });
  await seedDoc(`deleted_accounts/${uid}`, { at: 1 });
  await assertFails(getDoc(doc(realUser(uid).firestore(), 'users', uid, 'jp_usage', '2026-12')));
});
