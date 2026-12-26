// Tests for _project_guard.js (docs/standards.md S10;
// docs/plans/2026-12-23-standards-enforcement.md, Task 5, End state 3).
// Needs no emulator: each require runs in a child node process with its own
// GCLOUD_PROJECT, so the guard runs fresh at require time.
// Run: node --test firebase/rules-tests/project_guard.test.js
'use strict';

const { test } = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const {
  PRODUCTION_PROJECT_ID,
  DEFAULT_PROJECT_ID,
  projectIdFor,
} = require('./_project_guard');

const GUARD = path.join(__dirname, '_project_guard.js');

/// Requires the guard in a child node process whose GCLOUD_PROJECT is [project], or unset
/// when [project] is undefined. Returns the exit status, stdout and stderr.
function requireGuardWith(project) {
  const env = { ...process.env };
  delete env.GCLOUD_PROJECT;
  if (project !== undefined) env.GCLOUD_PROJECT = project;
  const script = `process.stdout.write(require(${JSON.stringify(GUARD)}).PROJECT_ID)`;
  const r = spawnSync(process.execPath, ['-e', script], { env, encoding: 'utf8' });
  return { status: r.status, stdout: r.stdout, stderr: r.stderr };
}

test('requiring the guard with GCLOUD_PROJECT set to the live project throws', () => {
  const r = requireGuardWith(PRODUCTION_PROJECT_ID);
  assert.notEqual(r.status, 0);
  assert.equal(r.stdout, '');
  assert.match(r.stderr, /GCLOUD_PROJECT is the live project/);
});

test('with no GCLOUD_PROJECT the guard gives the demo project', () => {
  const r = requireGuardWith(undefined);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(r.stdout, DEFAULT_PROJECT_ID);
  assert.match(DEFAULT_PROJECT_ID, /^demo-/);
});

test('the guard gives the emulator project that GCLOUD_PROJECT names', () => {
  const r = requireGuardWith('demo-other');
  assert.equal(r.status, 0, r.stderr);
  assert.equal(r.stdout, 'demo-other');
});

test('projectIdFor throws on the live project and passes any other id', () => {
  assert.throws(() => projectIdFor({ GCLOUD_PROJECT: PRODUCTION_PROJECT_ID }), /live project/);
  assert.equal(projectIdFor({}), DEFAULT_PROJECT_ID);
  assert.equal(projectIdFor({ GCLOUD_PROJECT: '' }), DEFAULT_PROJECT_ID);
  assert.equal(projectIdFor({ GCLOUD_PROJECT: 'demo-x' }), 'demo-x');
});
