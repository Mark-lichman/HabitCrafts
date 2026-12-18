// Tests for the pure goal transform of tool/migrate_practice_days.mjs (plan 2026-12-16,
// Task 14, operator ruling 2026-12-17). The script itself touches Firestore and never runs
// here: only `migrateGoal`, `parseArgs` and `goalsPath` do.
// Run: node --test tool/migrate_practice_days.test.mjs   (or bash tool/migrate_practice_days.test.sh)

import { test } from 'node:test';
import assert from 'node:assert/strict';

import { migrateGoal, parseArgs, goalsPath, describeChange } from './migrate_practice_days.mjs';

test('a goal with lessonsPerWeek gets practiceDaysPerWeek and loses the old key', () => {
  const before = { title: 'Order coffee', lessonsPerWeek: 4, sizeEstimate: 300 };
  const after = migrateGoal(before);
  assert.deepEqual(after, { title: 'Order coffee', practiceDaysPerWeek: 4, sizeEstimate: 300 });
  assert.equal('lessonsPerWeek' in after, false);
});

test('the transform leaves its input unchanged', () => {
  const before = { lessonsPerWeek: 5, nested: { a: 1 } };
  const copy = structuredClone(before);
  migrateGoal(before);
  assert.deepEqual(before, copy);
});

test('a goal with no lessonsPerWeek needs no change', () => {
  assert.equal(migrateGoal({ title: 'x' }), null);
  assert.equal(migrateGoal({ practiceDaysPerWeek: 3 }), null);
  assert.equal(migrateGoal({}), null);
});

test('a goal that already holds practiceDaysPerWeek keeps it and drops the old key', () => {
  // The newer build wrote practiceDaysPerWeek last, so its value wins.
  assert.deepEqual(migrateGoal({ lessonsPerWeek: 2, practiceDaysPerWeek: 6 }),
    { practiceDaysPerWeek: 6 });
});

test('an odd stored value moves as it is, for the app reader to judge', () => {
  assert.deepEqual(migrateGoal({ lessonsPerWeek: 'five' }), { practiceDaysPerWeek: 'five' });
  assert.deepEqual(migrateGoal({ lessonsPerWeek: null }), { practiceDaysPerWeek: null });
});

test('the args default to a dry run and need a uid', () => {
  assert.deepEqual(parseArgs(['abc123']), { uid: 'abc123', apply: false, project: 'tiny-habits-jf61nl' });
  assert.deepEqual(parseArgs(['--apply', 'abc123']).apply, true);
  assert.equal(parseArgs(['abc123', '--project', 'p2']).project, 'p2');
  assert.throws(() => parseArgs([]), /uid/);
  assert.throws(() => parseArgs(['--apply']), /uid/);
  assert.throws(() => parseArgs(['a', 'b']), /one uid/);
  assert.throws(() => parseArgs(['a', '--force']), /unknown/);
  assert.throws(() => parseArgs(['a/b']), /uid/);
});

test('the script touches only the given account goals', () => {
  assert.equal(goalsPath('abc123'), 'users/abc123/jp_goals');
});

test('each change prints the goal id, the old key and the new key', () => {
  const line = describeChange('big-coffee', { lessonsPerWeek: 4 }, { practiceDaysPerWeek: 4 });
  assert.match(line, /big-coffee/);
  assert.match(line, /lessonsPerWeek=4/);
  assert.match(line, /practiceDaysPerWeek=4/);
});
