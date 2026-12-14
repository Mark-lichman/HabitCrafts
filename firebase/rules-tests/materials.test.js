// Rules for the learner's material and profile (plan 2026-12-11-onboarding, Task 7, D6, D7,
// A2, End state 3).
//
// The material documents users/{uid}/jp_materials/{id} and the profile documents
// users/{uid}/jp_profile/{doc} are the owner's alone: read and write while signed in with a
// real account, users/{uid} exists and no deleted_accounts marker does. Another user, an
// anonymous user and a signed-out client get nothing. The samples in Storage under
// samples/jp/ are readable by any signed-in, non-anonymous user and closed to every client
// write (A2). Runs on the Storage and Firestore emulators under `firebase emulators:exec`
// (see package.json). Every test uses its own uids.
'use strict';

const { test, before, after } = require('node:test');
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

/** A fresh uid, so no two tests share a document. */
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

/** A Firestore document written past the rules. */
async function seedDoc(docPath, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), docPath), data);
  });
}

/** A Storage file written past the rules, as course_upload.py writes it with the admin SDK. */
async function seedFile(filePath, text = '{}') {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.storage().ref(filePath).putString(text);
  });
}

/** The account, as sign-up leaves it: the users/{uid} profile. */
async function seedAccount(uid) {
  await seedDoc(`users/${uid}`, { uid, display_name: 'Learner' });
}

function starter() {
  return { kind: 'starter', addedAt: new Date('2026-12-11T09:00:00Z') };
}

function sample() {
  return { kind: 'sample', sampleId: 'mari-l30', addedAt: new Date('2026-12-11T09:00:00Z') };
}

// Each owner-only collection this task opens, with a document the app writes there.
const COLLECTIONS = [
  { name: 'jp_materials', id: 'starter', data: starter },
  { name: 'jp_profile', id: 'onboarding', data: () => ({ step: 'material', done: false }) },
];

for (const c of COLLECTIONS) {
  const ref = (db, uid) => doc(db, 'users', uid, c.name, c.id);

  test(`${c.name}: the owner reads, writes, lists and deletes their own`, async () => {
    const uid = newUid('alice');
    await seedAccount(uid);
    const db = realUser(uid).firestore();
    await assertSucceeds(setDoc(ref(db, uid), c.data()));
    await assertSucceeds(getDoc(ref(db, uid)));
    await assertSucceeds(getDocs(collection(db, 'users', uid, c.name)));
    await assertSucceeds(deleteDoc(ref(db, uid)));
  });

  test(`${c.name}: another user, an anonymous user and a signed-out client get nothing`, async () => {
    const uid = newUid('alice');
    const other = newUid('bob');
    await seedAccount(uid);
    await seedAccount(other);
    await seedDoc(`users/${uid}/${c.name}/${c.id}`, c.data());
    for (const ctx of [realUser(other), anonymousUser(uid), signedOut()]) {
      const db = ctx.firestore();
      await assertFails(getDoc(ref(db, uid)));
      await assertFails(getDocs(collection(db, 'users', uid, c.name)));
      await assertFails(setDoc(ref(db, uid), c.data()));
      await assertFails(deleteDoc(ref(db, uid)));
    }
  });

  test(`${c.name}: nothing without a users/{uid} profile or after account delete`, async () => {
    const uid = newUid('alice');
    await assertFails(setDoc(ref(realUser(uid).firestore(), uid), c.data()));

    await seedAccount(uid);
    await assertSucceeds(setDoc(ref(realUser(uid).firestore(), uid), c.data()));
    await seedDoc(`deleted_accounts/${uid}`, { at: 1 });
    await assertFails(getDoc(ref(realUser(uid).firestore(), uid)));
    await assertFails(setDoc(ref(realUser(uid).firestore(), uid), c.data()));
  });
}

test('jp_materials: the owner adds a sample beside the starter course', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  const db = realUser(uid).firestore();
  await assertSucceeds(setDoc(doc(db, 'users', uid, 'jp_materials', 'starter'), starter()));
  await assertSucceeds(
    setDoc(doc(db, 'users', uid, 'jp_materials', 'sample-mari-l30'), sample()));
  const snap = await assertSucceeds(getDocs(collection(db, 'users', uid, 'jp_materials')));
  if (snap.size !== 2) throw new Error(`expected 2 materials, got ${snap.size}`);
});

test('samples: a signed-in learner reads a sample, and no client writes one (A2)', async () => {
  const uid = newUid('alice');
  await seedFile('samples/jp/index.json', '{"samples": []}');
  await seedFile('samples/jp/mari-l30/manifest.json');
  await seedFile('samples/jp/mari-l30/jp_lessons.json');
  await seedFile('samples/jp/mari-l30/img/S_01.webp', 'webp');
  const storage = realUser(uid).storage();
  await assertSucceeds(storage.ref('samples/jp/index.json').getMetadata());
  await assertSucceeds(storage.ref('samples/jp/mari-l30/manifest.json').getMetadata());
  await assertSucceeds(storage.ref('samples/jp/mari-l30/jp_lessons.json').getMetadata());
  await assertSucceeds(storage.ref('samples/jp/mari-l30/img/S_01.webp').getMetadata());
  await assertFails(storage.ref('samples/jp/mari-l30/jp_lessons.json').putString('{}'));
  await assertFails(storage.ref('samples/jp/new/jp_lessons.json').putString('{}'));
});

test('samples: an anonymous user and a signed-out client cannot read one', async () => {
  const uid = newUid('anon');
  await seedFile('samples/jp/mari-l30/jp_lessons.json');
  await assertFails(
    anonymousUser(uid).storage().ref('samples/jp/mari-l30/jp_lessons.json').getMetadata());
  await assertFails(
    signedOut().storage().ref('samples/jp/mari-l30/jp_lessons.json').getMetadata());
});
