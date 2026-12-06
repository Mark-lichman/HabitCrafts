// Rules for the learner's course material (plan 2026-11-30-learning-mastery-build,
// Task 19, D4, End state 13).
//
// The course files sit in Storage under users/{uid}/course/, and their manifest is the
// Firestore document users/{uid}/jp_course/manifest. Only the owner, signed in with a real
// account, may read the files or the manifest. Everything under users/{uid}/ in Storage is
// owner-only, and the shared app files outside users/ stay readable by any signed-in user.
// The manifest is written by pipeline/jp/publish.py with the admin SDK, so no client may
// write it. Runs on the Storage and Firestore emulators under `firebase emulators:exec`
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
const { doc, getDoc, setDoc, deleteDoc } = require('firebase/firestore');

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

/** A fresh uid, so no two tests share a folder. */
function newUid(name) {
  return `${name}-${randomUUID()}`;
}

function realUser(uid) {
  return env.authenticatedContext(uid, { firebase: { sign_in_provider: 'google.com' } });
}

function anonymousUser(uid) {
  return env.authenticatedContext(uid, { firebase: { sign_in_provider: 'anonymous' } });
}

function signedOut() {
  return env.unauthenticatedContext();
}

/** A Storage file written past the rules, as publish.py writes it with the admin SDK. */
async function seedFile(filePath, text = '{}') {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.storage().ref(filePath).putString(text);
  });
}

/** A Firestore document written past the rules. */
async function seedDoc(docPath, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), docPath), data);
  });
}

/** The account, as sign-up leaves it: the users/{uid} profile. */
async function seedAccount(uid) {
  await seedDoc(`users/${uid}`, { uid, display_name: 'Learner' });
}

function lessonsFile(uid) {
  return `users/${uid}/course/jp_lessons.json`;
}

function pictureFile(uid) {
  return `users/${uid}/course/img/L02_00.webp`;
}

function manifest() {
  return {
    files: { 'jp_lessons.json': 'a1', 'jp_grammar.json': 'b2' },
    pictures: { 'L02_00.webp': 'c3' },
  };
}

function manifestRef(db, uid) {
  return doc(db, 'users', uid, 'jp_course', 'manifest');
}

test('course files: the owner reads and writes their own course', async () => {
  const uid = newUid('alice');
  await seedFile(lessonsFile(uid));
  await seedFile(pictureFile(uid), 'png');
  const storage = realUser(uid).storage();
  await assertSucceeds(storage.ref(lessonsFile(uid)).getMetadata());
  await assertSucceeds(storage.ref(pictureFile(uid)).getMetadata());
  await assertSucceeds(storage.ref(`users/${uid}/course/jp_grammar.json`).putString('{}'));
});

test('course files: another signed-in user can neither read nor write them', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedFile(lessonsFile(uid));
  await seedFile(pictureFile(uid), 'png');
  const storage = realUser(other).storage();
  await assertFails(storage.ref(lessonsFile(uid)).getMetadata());
  await assertFails(storage.ref(pictureFile(uid)).getMetadata());
  await assertFails(storage.ref(lessonsFile(uid)).putString('{"lessons": []}'));
});

test('course files: an anonymous user cannot read them, even under their own uid', async () => {
  const uid = newUid('anon');
  await seedFile(lessonsFile(uid));
  const storage = anonymousUser(uid).storage();
  await assertFails(storage.ref(lessonsFile(uid)).getMetadata());
  await assertFails(storage.ref(lessonsFile(uid)).putString('{}'));
});

test('course files: a signed-out client can neither read nor write them', async () => {
  const uid = newUid('alice');
  await seedFile(lessonsFile(uid));
  const storage = signedOut().storage();
  await assertFails(storage.ref(lessonsFile(uid)).getMetadata());
  await assertFails(storage.ref(lessonsFile(uid)).putString('{}'));
});

test('storage: every file under users/{uid}/ is owner-only, not just the course', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedFile(`users/${uid}/uploads/photo.png`, 'png');
  await assertSucceeds(realUser(uid).storage().ref(`users/${uid}/uploads/photo.png`).getMetadata());
  await assertFails(realUser(other).storage().ref(`users/${uid}/uploads/photo.png`).getMetadata());
});

test('storage: the shared app files stay readable by a signed-in user and closed to writes', async () => {
  const uid = newUid('alice');
  await seedFile('icons/star.png', 'png');
  await seedFile('top-level.png', 'png');
  const storage = realUser(uid).storage();
  await assertSucceeds(storage.ref('icons/star.png').getMetadata());
  await assertSucceeds(storage.ref('top-level.png').getMetadata());
  await assertFails(storage.ref('icons/star.png').putString('x'));
  await assertFails(signedOut().storage().ref('icons/star.png').getMetadata());
  await assertFails(anonymousUser(uid).storage().ref('icons/star.png').getMetadata());
});

test('jp_course: the owner reads their manifest and cannot write it', async () => {
  const uid = newUid('alice');
  await seedAccount(uid);
  await seedDoc(`users/${uid}/jp_course/manifest`, manifest());
  const db = realUser(uid).firestore();
  await assertSucceeds(getDoc(manifestRef(db, uid)));
  await assertFails(setDoc(manifestRef(db, uid), manifest()));
  await assertFails(deleteDoc(manifestRef(db, uid)));
});

test('jp_course: another signed-in user, an anonymous user and a signed-out client cannot read it', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedAccount(uid);
  await seedAccount(other);
  await seedDoc(`users/${uid}/jp_course/manifest`, manifest());
  await assertFails(getDoc(manifestRef(realUser(other).firestore(), uid)));
  await assertFails(setDoc(manifestRef(realUser(other).firestore(), uid), manifest()));
  await assertFails(getDoc(manifestRef(anonymousUser(uid).firestore(), uid)));
  await assertFails(getDoc(manifestRef(signedOut().firestore(), uid)));
});

test('jp_course: no read without a users/{uid} profile or after account delete', async () => {
  const uid = newUid('alice');
  await seedDoc(`users/${uid}/jp_course/manifest`, manifest());
  await assertFails(getDoc(manifestRef(realUser(uid).firestore(), uid)));

  await seedAccount(uid);
  await assertSucceeds(getDoc(manifestRef(realUser(uid).firestore(), uid)));
  await seedDoc(`deleted_accounts/${uid}`, { at: 1 });
  await assertFails(getDoc(manifestRef(realUser(uid).firestore(), uid)));
});
