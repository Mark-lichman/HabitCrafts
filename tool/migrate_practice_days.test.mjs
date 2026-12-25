// Tests for the pure goal transform of tool/migrate_practice_days.mjs (plan 2026-12-16,
// Task 14, operator ruling 2026-12-17). The script never reaches Firestore here: the pure
// exports run in process, and the entry tests run the script with no uid, or with a uid and
// no --project, so it stops at an argument error before it loads firebase-admin.
// Run: node --test tool/migrate_practice_days.test.mjs   (or bash tool/migrate_practice_days.test.sh)

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, symlinkSync, unlinkSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  migrateGoal,
  parseArgs,
  goalsPath,
  describeChange,
  isEntryScript,
} from './migrate_practice_days.mjs';

const SCRIPT_URL = new URL('./migrate_practice_days.mjs', import.meta.url).href;
const SCRIPT_PATH = fileURLToPath(SCRIPT_URL);
const TOOL_DIR = fileURLToPath(new URL('.', import.meta.url));

/// Runs [fn] with a temp dir that holds `tool`, a junction (a dir symlink off Windows) to
/// this tool dir, then removes the temp dir. The link is unlinked first, so the tool dir stays.
function withLinkedToolDir(fn) {
  const dir = mkdtempSync(join(tmpdir(), 'migrate-practice-days-'));
  const link = join(dir, 'tool');
  symlinkSync(TOOL_DIR, link, 'junction');
  try {
    return fn(link);
  } finally {
    unlinkSync(link);
    rmSync(dir, { recursive: true, force: true });
  }
}

/// The script's exit status and stderr when node runs it at [scriptPath] with no arguments.
function runWithNoArgs(scriptPath) {
  const r = spawnSync(process.execPath, [scriptPath], { encoding: 'utf8' });
  return { status: r.status, stderr: r.stderr };
}

test('run by its own path, the script runs main and prints the usage error', () => {
  const r = runWithNoArgs(SCRIPT_PATH);
  assert.equal(r.status, 1);
  assert.match(r.stderr, /usage: node tool\/migrate_practice_days\.mjs/);
});

test('run through a junction or symlink, the script still runs main', () => {
  withLinkedToolDir((link) => {
    const r = runWithNoArgs(join(link, 'migrate_practice_days.mjs'));
    assert.equal(r.status, 1);
    assert.match(r.stderr, /usage: node tool\/migrate_practice_days\.mjs/);
  });
});

test('isEntryScript matches the module by realpath and rejects every other path', () => {
  assert.equal(isEntryScript(SCRIPT_PATH, SCRIPT_URL), true);
  withLinkedToolDir((link) => {
    assert.equal(isEntryScript(join(link, 'migrate_practice_days.mjs'), SCRIPT_URL), true);
  });
  assert.equal(isEntryScript(undefined, SCRIPT_URL), false);
  assert.equal(isEntryScript('', SCRIPT_URL), false);
  assert.equal(isEntryScript(join(TOOL_DIR, 'no_such_script.mjs'), SCRIPT_URL), false);
  assert.equal(isEntryScript(fileURLToPath(import.meta.url), SCRIPT_URL), false);
});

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

test('run with a uid but no --project, the script exits nonzero before it loads firebase-admin', () => {
  const r = spawnSync(process.execPath, [SCRIPT_PATH, 'abc123'], { encoding: 'utf8' });
  assert.equal(r.status, 1);
  assert.match(r.stderr, /--project/);
  assert.doesNotMatch(r.stderr, /firebase-admin/);
});

test('the args need --project and default to a dry run', () => {
  assert.deepEqual(parseArgs(['abc123', '--project', 'p2']), { uid: 'abc123', apply: false, project: 'p2' });
  assert.deepEqual(parseArgs(['--apply', 'abc123', '--project', 'p2']).apply, true);
  assert.throws(() => parseArgs(['abc123']), /--project/);
  assert.throws(() => parseArgs(['--apply', 'abc123']), /--project/);
  assert.throws(() => parseArgs(['abc123', '--project']), /--project needs an id/);
});

test('the args need a uid', () => {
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
