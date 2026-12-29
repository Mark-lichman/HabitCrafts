// Rules for the subject requests: users/{uid}/subject_requests/{subject} (plan
// 2026-12-26-two-trees-and-design-gaps, Task 2.3, D13, PIN-13, End state 6).
//
// Only the owner, through jpOwner(uid), may create and read a request, and no client may
// update or delete one. So a second write for the same subject is refused and leaves the
// first record unchanged. Runs on the Firestore emulator under `firebase emulators:exec`
// (see package.json). Every test uses its own uids.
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
  getDoc,
  setDoc,
  updateDoc,
  deleteDoc,
  deleteField,
  serverTimestamp,
  Timestamp,
} = require('firebase/firestore');

const { PROJECT_ID } = require('./_project_guard');

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
    },
  });
});

after(async () => {
  if (env) await env.cleanup();
});

/** A fresh uid, so no two tests share a profile. */
function newUid(name) {
  return `${name}-${randomUUID()}`;
}

/** A document written past the rules. */
async function seed(docPath, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), docPath), data);
  });
}

/** The users/{uid} profile, written past the rules as sign-up would. */
async function seedProfile(uid) {
  await seed(`users/${uid}`, { uid, display_name: 'Learner' });
}

/** The data of a document read past the rules, or null when it is absent. */
async function stored(docPath) {
  let data = null;
  await env.withSecurityRulesDisabled(async (ctx) => {
    const snap = await getDoc(doc(ctx.firestore(), docPath));
    data = snap.exists() ? snap.data() : null;
  });
  return data;
}

function owner(uid) {
  return env.authenticatedContext(uid, { firebase: { sign_in_provider: 'google.com' } }).firestore();
}

function anonymous(uid) {
  return env.authenticatedContext(uid, { firebase: { sign_in_provider: 'anonymous' } }).firestore();
}

function signedOut() {
  return env.unauthenticatedContext().firestore();
}

function requestRef(db, uid, subject = 'spanish') {
  return doc(db, 'users', uid, 'subject_requests', subject);
}

/** A request as SubjectRequestStore.request saves it (subject_request_store.dart). */
function request(subject = 'spanish') {
  return { subject, requestedAt: serverTimestamp() };
}

/** A request already saved, with a fixed time, so a test can see it unchanged. */
const FIRST_TIME = Timestamp.fromMillis(1766000000000);

test('subject_requests: the owner can create and read a request', async () => {
  const uid = newUid('alice');
  await seedProfile(uid);
  const db = owner(uid);
  await assertSucceeds(setDoc(requestRef(db, uid), request()));
  const snap = await assertSucceeds(getDoc(requestRef(db, uid)));
  assert.equal(snap.data().subject, 'spanish');
  assert.ok(snap.data().requestedAt instanceof Timestamp);
});

test('subject_requests: a second write for the same subject is refused and leaves the record unchanged', async () => {
  const uid = newUid('alice');
  await seedProfile(uid);
  const docPath = `users/${uid}/subject_requests/spanish`;
  await seed(docPath, { subject: 'spanish', requestedAt: FIRST_TIME });
  const db = owner(uid);
  await assertFails(setDoc(requestRef(db, uid), request()));
  await assertFails(updateDoc(requestRef(db, uid), { requestedAt: serverTimestamp() }));
  await assertFails(updateDoc(requestRef(db, uid), { requestedAt: deleteField() }));
  await assertFails(deleteDoc(requestRef(db, uid)));
  const data = await stored(docPath);
  assert.equal(data.subject, 'spanish');
  assert.ok(data.requestedAt.isEqual(FIRST_TIME));
  assert.deepEqual(Object.keys(data).sort(), ['requestedAt', 'subject']);
});

test('subject_requests: a create with other fields, a client time or no subject is refused', async () => {
  const uid = newUid('alice');
  await seedProfile(uid);
  const db = owner(uid);
  await assertFails(setDoc(requestRef(db, uid, 'a'), { ...request('a'), extra: true }));
  await assertFails(setDoc(requestRef(db, uid, 'b'), { subject: 'b', requestedAt: FIRST_TIME }));
  await assertFails(setDoc(requestRef(db, uid, 'c'), { requestedAt: serverTimestamp() }));
  await assertFails(setDoc(requestRef(db, uid, 'd'), { subject: 7, requestedAt: serverTimestamp() }));
});

test('subject_requests: another account can neither write nor read a request', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedProfile(uid);
  await seedProfile(other);
  const db = owner(other);
  await assertFails(setDoc(requestRef(db, uid), request()));
  assert.equal(await stored(`users/${uid}/subject_requests/spanish`), null);
  await seed(`users/${uid}/subject_requests/french`, { subject: 'french', requestedAt: FIRST_TIME });
  await assertFails(getDoc(requestRef(db, uid, 'french')));
});

test('subject_requests: an anonymous or signed-out client cannot write a request', async () => {
  const uid = newUid('anon');
  await seedProfile(uid);
  await assertFails(setDoc(requestRef(anonymous(uid), uid), request()));
  await assertFails(setDoc(requestRef(signedOut(), uid), request()));
  assert.equal(await stored(`users/${uid}/subject_requests/spanish`), null);
});

test('subject_requests: a write after account delete is refused', async () => {
  const uid = newUid('alice');
  await seedProfile(uid);
  const db = owner(uid);
  await assertSucceeds(setDoc(requestRef(db, uid, 'french'), request('french')));
  // Account delete writes the marker and removes users/{uid} past the rules, as the
  // deleteAllUserData trigger does (custom_cloud_functions/delete_all_user_data.js).
  await seed(`deleted_accounts/${uid}`, { deletedAt: 1766000000000 });
  await env.withSecurityRulesDisabled(async (ctx) => {
    await deleteDoc(doc(ctx.firestore(), 'users', uid));
    await deleteDoc(doc(ctx.firestore(), 'users', uid, 'subject_requests', 'french'));
  });
  await assertFails(setDoc(requestRef(db, uid), request()));
  assert.equal(await stored(`users/${uid}/subject_requests/spanish`), null);
  // The marker alone refuses the write, even if the device recreates users/{uid}.
  await seedProfile(uid);
  await assertFails(setDoc(requestRef(db, uid), request()));
  assert.equal(await stored(`users/${uid}/subject_requests/spanish`), null);
});
