// Account delete removes the synced record and the goals (End states 8 and 17,
// PIN-13 and PIN-14; plan 2026-11-30, Task 14, D7).
//
// Runs under `firebase emulators:exec` with the Auth, Functions, Firestore and
// Storage emulators (see package.json). The test deletes a real Auth user, so
// the real `deleteAllUserData` trigger in custom_cloud_functions runs, and the
// test waits until it has emptied users/{uid}/jp_events, jp_days, devices,
// jp_goals, jp_materials and jp_profile. The app's Delete Account deletes the
// Auth user only, so this trigger is the one path that deletes the data
// (plan 2026-12-11 Task 2, A5, #385).
//
// An uploaded study sheet leaves three things: its files in Storage under
// users/{uid}/sheets/{id}/, its `sheet` material in jp_materials and the
// usage count in jp_usage (plan 2026-12-16-sheet-upload-and-extraction,
// Task 1, D8, End state 1). The sheet test uploads the files to the Storage
// emulator, deletes the account, then polls Firestore and Storage apart until
// each is empty. The trigger's admin SDK deletes from the emulator's default
// bucket, `<project>.appspot.com`, so the test reads and writes that bucket.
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
  getDocs,
  collection,
  setDoc,
  deleteDoc,
} = require('firebase/firestore');

const PROJECT_ID = process.env.GCLOUD_PROJECT || 'demo-habitcrafts';
const AUTH_HOST = process.env.FIREBASE_AUTH_EMULATOR_HOST || '127.0.0.1:9099';
const AUTH_ADMIN = `http://${AUTH_HOST}/identitytoolkit.googleapis.com/v1/projects/${PROJECT_ID}`;

/** The trigger starts a Node worker on first use, so allow it some time. */
const CASCADE_TIMEOUT_MS = 60000;

/**
 * The bucket `admin.storage().bucket()` names inside the Functions emulator:
 * its admin config for a demo project sets `storageBucket` to
 * `<project>.appspot.com`. The rules-unit-testing default, `gs://<project>`,
 * is a different bucket, so the sheet test names this one.
 */
const DEFAULT_BUCKET = `gs://${process.env.STORAGE_BUCKET_URL || `${PROJECT_ID}.appspot.com`}`;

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

/** Calls the Auth emulator's admin API. `Bearer owner` is its admin token. */
async function authAdmin(route, body) {
  const res = await fetch(`${AUTH_ADMIN}/${route}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: 'Bearer owner' },
    body: JSON.stringify(body),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`Auth emulator ${route} returned ${res.status}: ${text}`);
  return text ? JSON.parse(text) : {};
}

async function createAuthUser(uid) {
  await authAdmin('accounts', {
    localId: uid,
    email: `${uid}@example.com`,
    password: 'not-a-real-password',
  });
}

async function deleteAuthUser(uid) {
  await authAdmin('accounts:delete', { localId: uid });
}

/** A document read or written past the rules, as the admin SDK would. */
async function asAdmin(fn) {
  let result;
  await env.withSecurityRulesDisabled(async (ctx) => {
    result = await fn(ctx.firestore());
  });
  return result;
}

async function countDocs(uid, sub) {
  return asAdmin(async (db) => (await getDocs(collection(db, 'users', uid, sub))).size);
}

async function exists(docPath) {
  return asAdmin(async (db) => (await getDoc(doc(db, docPath))).exists());
}

/** Polls until `check` returns true, or fails with the last state seen. */
async function waitFor(check, describe) {
  const deadline = Date.now() + CASCADE_TIMEOUT_MS;
  for (;;) {
    if (await check()) return;
    if (Date.now() > deadline) {
      throw new Error(`timed out after ${CASCADE_TIMEOUT_MS} ms: ${await describe()}`);
    }
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
}

function owner(uid) {
  return env.authenticatedContext(uid, { firebase: { sign_in_provider: 'password' } }).firestore();
}

function event(id) {
  return {
    id,
    deviceId: 'device-a',
    eventTime: 1763500000000,
    kind: 'attempt',
    body: { itemId: 'jp:kanji:日' },
  };
}

function day() {
  return {
    day: 20411,
    plan: '{"entries":[]}',
    position: 0,
    completed: false,
    deviceId: 'device-a',
    builtAt: 1763500000000,
  };
}

function goal() {
  return { kind: 'big', id: 'coffee', why: 'Talk with Takako-san.', status: 'active' };
}

/** A signed-up account that has synced from two devices and set a goal. */
async function seedSyncedAccount(uid) {
  await createAuthUser(uid);
  await asAdmin((db) => setDoc(doc(db, 'users', uid), { uid, display_name: 'Learner' }));
  const phone = owner(uid);
  const browser = owner(uid);
  await assertSucceeds(setDoc(doc(phone, 'users', uid, 'jp_events', 'p1'), event('p1')));
  await assertSucceeds(setDoc(doc(browser, 'users', uid, 'jp_events', 'b1'), event('b1')));
  await assertSucceeds(setDoc(doc(phone, 'users', uid, 'jp_days', '20411'), day()));
  await assertSucceeds(setDoc(doc(phone, 'users', uid, 'devices', 'device-a'), { lastSyncAt: 1 }));
  await assertSucceeds(setDoc(doc(browser, 'users', uid, 'devices', 'device-b'), { lastSyncAt: 1 }));
  await assertSucceeds(setDoc(doc(phone, 'users', uid, 'jp_goals', 'big-coffee'), goal()));
  // The onboarding plan's material choice and onboarding step (A5). They are
  // written past the rules, so the seed does not depend on their rule blocks.
  await asAdmin((db) =>
    setDoc(doc(db, 'users', uid, 'jp_materials', 'starter'), { kind: 'starter', addedAt: 1 }),
  );
  await asAdmin((db) =>
    setDoc(doc(db, 'users', uid, 'jp_profile', 'onboarding'), { step: 'goal', done: false }),
  );
}

async function cascadeState(uid) {
  return JSON.stringify({
    profile: await exists(`users/${uid}`),
    marker: await exists(`deleted_accounts/${uid}`),
    jp_events: await countDocs(uid, 'jp_events'),
    jp_days: await countDocs(uid, 'jp_days'),
    devices: await countDocs(uid, 'devices'),
    jp_goals: await countDocs(uid, 'jp_goals'),
    jp_materials: await countDocs(uid, 'jp_materials'),
    jp_profile: await countDocs(uid, 'jp_profile'),
  });
}

async function cascadeDone(uid) {
  return (
    !(await exists(`users/${uid}`)) &&
    (await countDocs(uid, 'jp_events')) === 0 &&
    (await countDocs(uid, 'jp_days')) === 0 &&
    (await countDocs(uid, 'devices')) === 0 &&
    (await countDocs(uid, 'jp_goals')) === 0 &&
    (await countDocs(uid, 'jp_materials')) === 0 &&
    (await countDocs(uid, 'jp_profile')) === 0
  );
}

test('deleting the Auth user empties jp_events, jp_days, devices, jp_goals, jp_materials and jp_profile (PIN-14, D7, A5)', async () => {
  const uid = `cascade-${randomUUID()}`;
  await seedSyncedAccount(uid);
  assert.equal(await countDocs(uid, 'jp_events'), 2);
  assert.equal(await countDocs(uid, 'jp_days'), 1);
  assert.equal(await countDocs(uid, 'devices'), 2);
  assert.equal(await countDocs(uid, 'jp_goals'), 1);
  assert.equal(await countDocs(uid, 'jp_materials'), 1);
  assert.equal(await countDocs(uid, 'jp_profile'), 1);

  await deleteAuthUser(uid);

  await waitFor(() => cascadeDone(uid), () => cascadeState(uid));
  assert.equal(
    await exists(`deleted_accounts/${uid}`),
    true,
    'the cleanup leaves a deleted_accounts marker',
  );
});

/** Every file under users/{uid}/sheets/ in the default bucket, read past the rules. */
async function sheetFiles(uid) {
  const names = [];
  await env.withSecurityRulesDisabled(async (ctx) => {
    const walk = async (ref) => {
      const page = await ref.listAll();
      names.push(...page.items.map((item) => item.fullPath));
      for (const prefix of page.prefixes) await walk(prefix);
    };
    await walk(ctx.storage(DEFAULT_BUCKET).ref(`users/${uid}/sheets`));
  });
  return names;
}

async function sheetFirestoreState(uid) {
  return {
    profile: await exists(`users/${uid}`),
    jp_materials: await countDocs(uid, 'jp_materials'),
    jp_usage: await countDocs(uid, 'jp_usage'),
  };
}

test('deleting the Auth user removes the uploaded sheet files, the sheet material and the usage count (D8, End state 1)', async () => {
  const uid = `sheet-cascade-${randomUUID()}`;
  await createAuthUser(uid);
  await asAdmin((db) => setDoc(doc(db, 'users', uid), { uid, display_name: 'Learner' }));

  // The owner uploads a sheet and adds its material, as the app does.
  const learner = env.authenticatedContext(uid, { firebase: { sign_in_provider: 'password' } });
  const bucket = learner.storage(DEFAULT_BUCKET);
  await assertSucceeds(bucket.ref(`users/${uid}/sheets/s1/page-1.pdf`).putString('%PDF'));
  await assertSucceeds(bucket.ref(`users/${uid}/sheets/s1/page-2.jpg`).putString('jpg'));
  await assertSucceeds(
    setDoc(doc(learner.firestore(), 'users', uid, 'jp_materials', 's1'), {
      kind: 'sheet',
      addedAt: 1,
    }),
  );
  // What the extraction function writes past the rules: the results and the count.
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.storage(DEFAULT_BUCKET).ref(`users/${uid}/sheets/s1/lean.json`).putString('{}');
  });
  await asAdmin((db) => setDoc(doc(db, 'users', uid, 'jp_usage', '2026-12'), { extractions: 1 }));

  assert.deepEqual((await sheetFiles(uid)).sort(), [
    `users/${uid}/sheets/s1/lean.json`,
    `users/${uid}/sheets/s1/page-1.pdf`,
    `users/${uid}/sheets/s1/page-2.jpg`,
  ]);
  assert.deepEqual(await sheetFirestoreState(uid), {
    profile: true,
    jp_materials: 1,
    jp_usage: 1,
  });

  await deleteAuthUser(uid);

  await waitFor(
    async () => {
      const s = await sheetFirestoreState(uid);
      return !s.profile && s.jp_materials === 0 && s.jp_usage === 0;
    },
    async () => JSON.stringify(await sheetFirestoreState(uid)),
  );
  await waitFor(
    async () => (await sheetFiles(uid)).length === 0,
    async () => JSON.stringify({ storage: await sheetFiles(uid) }),
  );
});

test('deleting the Auth user deletes the habits and group member states the app no longer deletes (#385)', async () => {
  const uid = `owned-${randomUUID()}`;
  const other = `other-${randomUUID()}`;
  await createAuthUser(uid);
  await asAdmin(async (db) => {
    const me = doc(db, 'users', uid);
    const them = doc(db, 'users', other);
    await setDoc(me, { uid, display_name: 'Learner' });
    await setDoc(doc(db, 'habits', `${uid}-h`), { user: me });
    await setDoc(doc(db, 'group_member_state', `${uid}-m`), { member: me });
    await setDoc(doc(db, 'habits', `${other}-h`), { user: them });
  });

  await deleteAuthUser(uid);

  await waitFor(
    async () =>
      !(await exists(`users/${uid}`)) &&
      !(await exists(`habits/${uid}-h`)) &&
      !(await exists(`group_member_state/${uid}-m`)),
    async () =>
      JSON.stringify({
        profile: await exists(`users/${uid}`),
        habit: await exists(`habits/${uid}-h`),
        memberState: await exists(`group_member_state/${uid}-m`),
      }),
  );
  assert.equal(await exists(`habits/${other}-h`), true, "another user's habit stays");
});

test('after account delete, a device that recreates users/{uid} still cannot write study data (PIN-13)', async () => {
  const uid = `recreate-${randomUUID()}`;
  await seedSyncedAccount(uid);
  await deleteAuthUser(uid);
  await waitFor(() => cascadeDone(uid), () => cascadeState(uid));

  // The browser still holds an unexpired token. The unchanged users rule lets
  // it recreate the profile, which used to reopen the jp rules.
  const browser = owner(uid);
  await assertSucceeds(setDoc(doc(browser, 'users', uid), { uid, display_name: 'Learner' }));

  await assertFails(setDoc(doc(browser, 'users', uid, 'jp_events', 'late'), event('late')));
  await assertFails(setDoc(doc(browser, 'users', uid, 'jp_days', '20412'), { ...day(), day: 20412 }));
  await assertFails(setDoc(doc(browser, 'users', uid, 'devices', 'device-b'), { lastSyncAt: 2 }));
  await assertFails(setDoc(doc(browser, 'users', uid, 'jp_goals', 'big-coffee'), goal()));
  assert.equal(await countDocs(uid, 'jp_goals'), 0);
  assert.equal(await countDocs(uid, 'jp_events'), 0);
  assert.equal(await countDocs(uid, 'jp_days'), 0);
  assert.equal(await countDocs(uid, 'devices'), 0);
});

test('deleted_accounts is admin only: no client may read or write a marker', async () => {
  const uid = `marker-${randomUUID()}`;
  await asAdmin((db) => setDoc(doc(db, 'deleted_accounts', uid), { deletedAt: 1 }));
  const db = owner(uid);
  await assertFails(getDoc(doc(db, 'deleted_accounts', uid)));
  await assertFails(getDocs(collection(db, 'deleted_accounts')));
  await assertFails(setDoc(doc(db, 'deleted_accounts', uid), { deletedAt: 2 }));
  await assertFails(deleteDoc(doc(db, 'deleted_accounts', uid)));
  // A user cannot plant a marker for themselves or for someone else.
  const fresh = `marker-${randomUUID()}`;
  await assertFails(setDoc(doc(owner(fresh), 'deleted_accounts', fresh), { deletedAt: 3 }));
  await assertFails(setDoc(doc(owner(fresh), 'deleted_accounts', uid), { deletedAt: 3 }));
});
