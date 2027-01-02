// lean.js against the shared lean cases (plan
// 2026-12-16-sheet-upload-and-extraction, Task 2, D10, PIN-10, End state 3).
// Run: node --test firebase/sheet_functions/*.test.js
//
// pipeline/jp/tests/fixtures/lean_cases.json holds each case's doc and the
// exact errors and warnings lean.py gives. pipeline/jp/tests/test_lean_cases.py
// runs the same file through lean.py, so the two validators agree word for
// word. No npm package: plain `node --test` (PIN-16).
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const lean = require('./lean.js');

const REPO = path.resolve(__dirname, '..', '..');
const FIXTURES = path.join(REPO, 'pipeline', 'jp', 'tests', 'fixtures');
const CASES = JSON.parse(fs.readFileSync(path.join(FIXTURES, 'lean_cases.json'), 'utf8')).cases;
const LEAN_PY = path.join(REPO, 'pipeline', 'jp', 'lean.py');

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, 'utf8'));
}

test('the shared cases cover valid, invalid and warned docs', () => {
  assert.ok(CASES.length >= 20);
  assert.equal(new Set(CASES.map((c) => c.name)).size, CASES.length);
  assert.ok(CASES.some((c) => !c.errors.length && !(c.warnings || []).length));
  assert.ok(CASES.some((c) => c.errors.length));
  assert.ok(CASES.some((c) => (c.warnings || []).length));
});

for (const c of CASES) {
  test(`errors: ${c.name}`, () => {
    assert.deepEqual(lean.errors(c.doc), c.errors);
  });
  if (!c.errors.length) {
    test(`warnings: ${c.name}`, () => {
      assert.deepEqual(lean.warnings(c.doc, c.counts), c.warnings || []);
    });
  }
}

test('the shared cases hold valid sheets with and without parts', () => {
  const valid = CASES.filter((c) => !c.errors.length).map((c) => c.doc);
  assert.ok(valid.some((doc) => doc.sheets.some((s) => s.parts)));
  assert.ok(valid.some((doc) => doc.unread && doc.sheets.length
    && doc.sheets.every((s) => !s.parts)));
});

test('the shared cases hold a count gap', () => {
  assert.ok(CASES.some((c) => (c.warnings || []).some((w) => w.startsWith('count gap:'))));
});

test('the made-up course lean file is valid', () => {
  assert.deepEqual(lean.errors(readJson(path.join(FIXTURES, 'course', lean.LEAN_FILE))), []);
});

test('each of the 12 sheet answer keys is valid', () => {
  const root = path.join(FIXTURES, 'sheets');
  const keys = fs.readdirSync(root)
    .map((d) => path.join(root, d, 'gold.json'))
    .filter((f) => fs.existsSync(f));
  assert.equal(keys.length, 12);
  for (const key of keys) {
    assert.deepEqual(lean.errors({ sheets: [readJson(key)] }), [], key);
  }
});

test('repr reads a value as Python writes it', () => {
  assert.equal(lean.repr("it's"), '"it\'s"');
  assert.equal(lean.repr('a\'b"c'), "'a\\'b\"c'");
  assert.equal(lean.repr('み\tず'), "'み\\tず'");
  assert.equal(lean.repr('x　'), "'x\\u3000'");
  assert.equal(lean.repr([1, 'a', true, null, 0.5]), "[1, 'a', True, None, 0.5]");
  assert.equal(lean.repr({ page: 1 }), "{'page': 1}");
  assert.equal(lean.repr(1e-7), '1e-07');
  assert.equal(lean.repr(1e21), '1e+21');
  // Python repr's exponent bounds: below 1e-4 and from 1e16 up, as Python 3 prints them.
  assert.equal(lean.repr(1e-5), '1e-05');
  assert.equal(lean.repr(1e16), '1e+16');
  assert.equal(lean.repr(-2.5e-5), '-2.5e-05');
  assert.equal(lean.repr(1.5e17), '1.5e+17');
  assert.equal(lean.repr(0.0001), '0.0001');
  assert.equal(lean.repr(1234.5), '1234.5');
  assert.equal(lean.repr(9999999999999998), '9999999999999998');
});

test('hiragana folds katakana and leaves the rest', () => {
  assert.equal(lean.hiragana('ニチ・ジツ ab'), 'にち・じつ ab');
});

// lean.py's module docstring is the one place the contract is written down.
// The model reads CONTRACT beside prompt.md, so the two texts must match.
test('CONTRACT is the contract text of lean.py\'s docstring', () => {
  const source = fs.readFileSync(LEAN_PY, 'utf8').replace(/\r\n/g, '\n');
  const docstring = source.slice(source.indexOf('"""') + 3, source.indexOf('"""', 3));
  const start = docstring.indexOf('The model copies what the page prints');
  const end = docstring.indexOf('\nCode builds, from these records');
  assert.ok(start > 0 && end > start, 'lean.py docstring no longer frames the contract');
  assert.equal(lean.CONTRACT, docstring.slice(start, end).trimEnd());
});
