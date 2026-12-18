// Rules for the learner's goals: users/{uid}/jp_goals (plan 2026-11-30,
// Task 14, D7, End state 13).
//
// Only the owner, signed in with a real account, may read or write their
// goals, and only while users/{uid} exists and no deleted_accounts marker
// does. Runs on the Firestore emulator under `firebase emulators:exec` (see
// package.json). Every test uses its own uids.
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
  getDoc,
  getDocs,
  collection,
  setDoc,
  updateDoc,
  deleteDoc,
  writeBatch,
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

/** A fresh uid, so no two tests share a profile. */
function newUid(name) {
  return `${name}-${randomUUID()}`;
}

/** The users/{uid} profile, written past the rules as sign-up would. */
async function seedProfile(uid) {
  await seed(`users/${uid}`, { uid, display_name: 'Learner' });
}

/** A document written past the rules. */
async function seed(docPath, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), docPath), data);
  });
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

function bigGoal(extra = {}) {
  return {
    kind: 'big',
    id: 'coffee',
    why: 'Talk with Takako-san.',
    endState: 'A 30-minute coffee in Japanese.',
    startDay: 300,
    dueDay: 450,
    checkInWeekday: 7,
    ifThen: { cue: 'I feel tired', action: 'do the daily practice' },
    status: 'active',
    ...extra,
  };
}

function goalRef(db, uid, id = 'big-coffee') {
  return doc(db, 'users', uid, 'jp_goals', id);
}

test('jp_goals: the owner can create, read, update and delete their goals', async () => {
  const uid = newUid('alice');
  await seedProfile(uid);
  const db = owner(uid);
  await assertSucceeds(setDoc(goalRef(db, uid), bigGoal()));
  await assertSucceeds(getDoc(goalRef(db, uid)));
  await assertSucceeds(getDocs(collection(db, 'users', uid, 'jp_goals')));
  await assertSucceeds(updateDoc(goalRef(db, uid), { status: 'paused' }));
  await assertSucceeds(setDoc(goalRef(db, uid), bigGoal({ status: 'dropped' })));
  await assertSucceeds(deleteDoc(goalRef(db, uid)));
});

/**
 * How many skills the starter tree batch tests save. jpOwner calls exists() twice per write, so
 * this many writes make 50 calls, past the documented cap of 20 access calls per batched write
 * when the backend caches none of them.
 */
const STARTER_TREE_SKILLS = 25;

/** The id of starter tree skill [n], counted from 1. */
function starterSkillId(n) {
  return `small-st-${n}`;
}

/**
 * One batch that sets starter tree skills 1 to STARTER_TREE_SKILLS under users/{uid}/jp_goals, as
 * GoalStore.saveSmallGoals does (lib/quiet_room/goals/goal_store.dart). Each skill gates on the
 * one before it, and the first has no gate.
 */
function starterTreeBatch(db, uid, extra = {}) {
  const batch = writeBatch(db);
  for (let n = 1; n <= STARTER_TREE_SKILLS; n += 1) {
    batch.set(goalRef(db, uid, starterSkillId(n)), {
      kind: 'small',
      id: `st-${n}`,
      bigGoalId: 'coffee',
      canDo: `Skill ${n}`,
      gate: n === 1 ? [] : [starterSkillId(n - 1)],
      ...extra,
    });
  }
  return batch;
}

/** The ids of the documents under users/{uid}/jp_goals, read past the rules. */
async function storedGoalIds(uid) {
  let ids = [];
  await env.withSecurityRulesDisabled(async (ctx) => {
    const snap = await getDocs(collection(ctx.firestore(), 'users', uid, 'jp_goals'));
    ids = snap.docs.map((d) => d.id);
  });
  return ids;
}

// The starter tree's Save writes every kept skill in one batch (plan 2026-12-09, Task 8, D2).
test('jp_goals: the owner can save a starter tree of 25 skills in one batch', async () => {
  const uid = newUid('alice');
  await seedProfile(uid);
  const db = owner(uid);
  await assertSucceeds(starterTreeBatch(db, uid).commit());
  const ids = await storedGoalIds(uid);
  const want = [];
  for (let n = 1; n <= STARTER_TREE_SKILLS; n += 1) want.push(starterSkillId(n));
  if (ids.length !== want.length || want.some((id) => !ids.includes(id))) {
    throw new Error(`stored ${JSON.stringify(ids.sort())}, want ${JSON.stringify(want)}`);
  }
  // A second Save of the same tree replaces every skill: the update arm of the same rule.
  await assertSucceeds(starterTreeBatch(db, uid, { status: 'paused' }).commit());
});

test('jp_goals: a starter tree batch from another user fails and saves no skill', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedProfile(uid);
  await seedProfile(other);
  await assertFails(starterTreeBatch(owner(other), uid).commit());
  const ids = await storedGoalIds(uid);
  if (ids.length !== 0) throw new Error(`stored ${JSON.stringify(ids)}, want none`);
});

test('jp_goals: one write to another account fails the whole starter tree batch', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedProfile(uid);
  await seedProfile(other);
  const db = owner(uid);
  const batch = starterTreeBatch(db, uid);
  batch.set(goalRef(db, other, 'small-st-stray'), { kind: 'small', id: 'st-stray' });
  await assertFails(batch.commit());
  const ids = await storedGoalIds(uid);
  if (ids.length !== 0) throw new Error(`stored ${JSON.stringify(ids)}, want none`);
});

test('jp_goals: another signed-in user can neither read nor write them', async () => {
  const uid = newUid('alice');
  const other = newUid('bob');
  await seedProfile(uid);
  await seedProfile(other);
  await seed(`users/${uid}/jp_goals/big-coffee`, bigGoal());
  const db = owner(other);
  await assertFails(getDoc(goalRef(db, uid)));
  await assertFails(getDocs(collection(db, 'users', uid, 'jp_goals')));
  await assertFails(setDoc(goalRef(db, uid, 'big-other'), bigGoal({ id: 'other' })));
  await assertFails(updateDoc(goalRef(db, uid), { status: 'dropped' }));
  await assertFails(deleteDoc(goalRef(db, uid)));
});

test('jp_goals: an anonymous user cannot touch goals, even under their own uid', async () => {
  const uid = newUid('anon');
  await seedProfile(uid);
  await seed(`users/${uid}/jp_goals/big-coffee`, bigGoal());
  const db = anonymous(uid);
  await assertFails(getDoc(goalRef(db, uid)));
  await assertFails(getDocs(collection(db, 'users', uid, 'jp_goals')));
  await assertFails(setDoc(goalRef(db, uid, 'big-other'), bigGoal({ id: 'other' })));
});

test('jp_goals: a signed-out client can neither read nor write them', async () => {
  const uid = newUid('alice');
  await seedProfile(uid);
  await seed(`users/${uid}/jp_goals/big-coffee`, bigGoal());
  const db = signedOut();
  await assertFails(getDoc(goalRef(db, uid)));
  await assertFails(setDoc(goalRef(db, uid, 'big-other'), bigGoal({ id: 'other' })));
});

test('jp_goals: no read or write without a users/{uid} profile', async () => {
  const uid = newUid('alice');
  const db = owner(uid);
  await assertFails(setDoc(goalRef(db, uid), bigGoal()));
  await assertFails(getDocs(collection(db, 'users', uid, 'jp_goals')));
});

test('jp_goals: no request passes while a deleted_accounts marker exists', async () => {
  const uid = newUid('alice');
  await seedProfile(uid);
  await seed(`users/${uid}/jp_goals/big-coffee`, bigGoal());
  await seed(`deleted_accounts/${uid}`, { deletedAt: 1763500000000 });
  const db = owner(uid);
  await assertFails(getDoc(goalRef(db, uid)));
  await assertFails(setDoc(goalRef(db, uid, 'big-other'), bigGoal({ id: 'other' })));
});
