// Rules for the retired top-level `goals` collection (Task 18, D7 and D12).
//
// The habit screens no longer read or write `goals`, so its rules are closed:
// no client may create, read, update or delete a document there, not even the
// user the document names. The old documents stay until the operator exports
// and clears them with admin credentials, which skip these rules.
//
// Runs on the Firestore emulator under `firebase emulators:exec` (see
// package.json).
'use strict';

const { test, before, after } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const { randomUUID } = require('node:crypto');
const {
  initializeTestEnvironment,
  assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  getDoc,
  getDocs,
  collection,
  query,
  where,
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
  });
});

after(async () => {
  if (env) await env.cleanup();
});

/** A fresh uid, so no two tests share documents. */
function newUid(name) {
  return `${name}-${randomUUID()}`;
}

/** An old goal document owned by [uid], written past the rules. */
async function seedGoal(uid) {
  const id = `goal-${randomUUID()}`;
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'goals', id), {
      name: 'Health',
      isPublic: false,
      user: doc(db, 'users', uid),
    });
  });
  return id;
}

test('the owner can no longer read an old goal', async () => {
  const uid = newUid('owner');
  const id = await seedGoal(uid);
  const db = env.authenticatedContext(uid).firestore();
  await assertFails(getDoc(doc(db, 'goals', id)));
});

test('the owner can no longer query their old goals', async () => {
  const uid = newUid('owner');
  await seedGoal(uid);
  const db = env.authenticatedContext(uid).firestore();
  await assertFails(
    getDocs(query(collection(db, 'goals'), where('user', '==', doc(db, 'users', uid)))),
  );
});

test('a signed-in user can no longer create a goal', async () => {
  const uid = newUid('owner');
  const db = env.authenticatedContext(uid).firestore();
  await assertFails(
    setDoc(doc(db, 'goals', `goal-${randomUUID()}`), {
      name: 'Health',
      isPublic: false,
      user: doc(db, 'users', uid),
    }),
  );
});

test('a signed-out caller can no longer create a goal', async () => {
  const db = env.unauthenticatedContext().firestore();
  await assertFails(setDoc(doc(db, 'goals', `goal-${randomUUID()}`), { name: 'Health' }));
});

test('the owner can no longer update or delete an old goal', async () => {
  const uid = newUid('owner');
  const id = await seedGoal(uid);
  const db = env.authenticatedContext(uid).firestore();
  await assertFails(updateDoc(doc(db, 'goals', id), { name: 'Fitness' }));
  await assertFails(deleteDoc(doc(db, 'goals', id)));
});
