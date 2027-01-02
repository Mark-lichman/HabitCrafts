// Page parts, unread pages and page sources in the lean contract (plan
// 2027-01-01-sheet-upload-flow, Task 1.1, End state 1).
// Run: node --test firebase/sheet_functions/parts.test.js
//
// The exact messages sit in pipeline/jp/tests/fixtures/lean_cases.json, which binds lean.js to
// lean.py. This file checks each rule on its own, and that the model is told about it.
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const lean = require('./lean.js');

/** A sheet of three pages: a pair on page 1, one entry of each other kind, and page 3 unread. */
function sheet() {
  return {
    sheets: [{
      id: 's1',
      notes: ['A tip box stays plain text.'],
      parts: [
        { id: '1-a', page: 1, box: [0, 0, 1, 0.5], name: 'Opposites', pair: ['1-big', '1-small'] },
        { id: '1-b', page: 1, box: [0, 0.5, 1, 1], name: 'Sentences' },
        { id: '2-a', page: 2, box: [0.1, 0.1, 0.9, 0.9], name: 'Verb table' },
      ],
      items: [
        { kind: 'word', surface: '大きい', kana: 'おおきい', en: 'big', part: '1-a', pairKey: '1-big' },
        { kind: 'word', surface: '小さい', kana: 'ちいさい', en: 'small', part: '1-a', pairKey: '1-small' },
      ],
      examples: [{ text: '水{みず}を 飲{の}みます。', en: 'I drink water.', part: '1-b' }],
      patterns: [{ pattern: '〜を', explain: 'marks the object', key: 'を', part: '1-b' }],
      tables: [{ cells: [['', 'polite'], ['drink', 'のみます']], marked: [[1, 1]], part: '2-a' }],
    }],
    unread: [{ page: 3, reason: 'blurry', source: 'photo' }],
    pages: [
      { page: 1, file: 'page-1.jpg', place: 1 },
      { page: 2, file: 'page-2.pdf', place: 1 },
      { page: 3, file: 'page-2.pdf', place: 2 },
    ],
  };
}

/** The errors of sheet() after [edit] changes it. */
function errorsAfter(edit) {
  const doc = sheet();
  edit(doc, doc.sheets[0]);
  return lean.errors(doc);
}

function refused(edit, reason) {
  const found = errorsAfter(edit);
  assert.equal(found.length, 1, JSON.stringify(found));
  assert.match(found[0], reason);
}

test('a sheet with parts, a pair, an unread page and page sources is valid', () => {
  assert.deepEqual(lean.errors(sheet()), []);
});

test('each new field is optional', () => {
  assert.deepEqual(errorsAfter((doc, s) => {
    delete doc.unread;
    delete doc.pages;
    delete s.parts;
    for (const f of ['items', 'examples', 'patterns', 'tables']) {
      s[f].forEach((entry) => { delete entry.part; delete entry.pairKey; });
    }
  }), []);
  assert.deepEqual(errorsAfter((doc, s) => { delete s.examples[0].part; }), []);
  assert.deepEqual(errorsAfter((doc) => { delete doc.unread[0].source; }), []);
});

test('an entry of each kind that names a missing part is refused', () => {
  for (const f of ['items', 'examples', 'patterns', 'tables']) {
    const k = f === 'items' ? 2 : 0;
    refused((doc, s) => {
      if (f === 'items') s.items.push({ kind: 'word', surface: 'ねこ', kana: 'ねこ', en: 'cat' });
      s[f][k].part = '1-z';
    }, /names part '1-z', which its record does not hold/);
  }
});

test('a part with no box, or with a box outside the page, is refused', () => {
  refused((doc, s) => { delete s.parts[1].box; }, /part 1: 'box' is not four fractions/);
  refused((doc, s) => { s.parts[1].box = [0, 0.5, 1.2, 1]; }, /part 1: 'box' is not four fractions/);
  refused((doc, s) => { s.parts[1].box = [0, -0.1, 1, 1]; }, /part 1: 'box' is not four fractions/);
  refused((doc, s) => { s.parts[1].box = [0.9, 0.5, 0.1, 1]; }, /not left, top, right, bottom/);
});

test('a page holds 1 to 8 parts', () => {
  const fill = (s, total) => {
    for (let n = 2; n < total; n += 1) {
      s.parts.push({ id: `1-x${n}`, page: 1, box: [0, 0, 1, 1], name: 'More' });
    }
  };
  assert.deepEqual(errorsAfter((doc, s) => fill(s, 8)), []);
  refused((doc, s) => fill(s, 9), /page 1 has 9 parts, more than 8/);
});

test('parts of one page count together when two records hold them', () => {
  refused((doc) => {
    const parts = [];
    for (let n = 0; n < 7; n += 1) {
      parts.push({ id: `1-y${n}`, page: 1, box: [0, 0, 1, 1], name: 'More' });
    }
    doc.sheets.push({ id: 's2', parts });
  }, /page 1 has 9 parts, more than 8/);
});

test('a pair names two different entries of its own part', () => {
  refused((doc, s) => { s.parts[0].pair = ['1-big', '1-none']; }, /pair key '1-none' names no entry/);
  refused((doc, s) => { s.items[1].part = '1-b'; }, /pair key '1-small' names no entry/);
  refused((doc, s) => { s.parts[0].pair = ['1-big', '1-big']; }, /'pair' is not two different keys/);
  refused((doc, s) => { s.parts[0].pair = ['1-big']; }, /'pair' is not two different keys/);
});

test('a pair key is unique in the whole sheet and starts with its real page number', () => {
  refused((doc, s) => { s.examples[0].pairKey = '1-big'; }, /pairKey '1-big' twice/);
  refused((doc) => {
    doc.sheets.push({
      id: 's2',
      parts: [{ id: '1-c', page: 1, box: [0, 0, 1, 1], name: 'More' }],
      examples: [{ text: 'はい。', en: 'Yes.', part: '1-c', pairKey: '1-big' }],
    });
  }, /pairKey '1-big' twice/);
  // 12-x is a key of page 12, not of page 1.
  refused((doc, s) => { s.examples[0].pairKey = '12-x'; }, /does not start with '1-'/);
  refused((doc, s) => {
    delete s.examples[0].part;
    s.examples[0].pairKey = '1-x';
  }, /'pairKey' with no 'part'/);
});

test('an entry whose pair lost its other entry keeps its key', () => {
  assert.deepEqual(errorsAfter((doc, s) => {
    s.items.pop();
    delete s.parts[0].pair;
  }), []);
});

test('a part id is unique in the whole sheet', () => {
  refused((doc, s) => { s.parts[1].id = '1-a'; s.examples = []; s.patterns = []; }, /part id '1-a' twice/);
});

test('an entry on an unread page is refused, an unread page with no entry is not', () => {
  refused((doc) => { doc.unread[0].page = 2; }, /table 0: is on page 2, which 'unread' lists/);
  assert.deepEqual(errorsAfter((doc, s) => { doc.unread[0].page = 2; s.tables = []; s.parts.pop(); }), []);
});

test('an unread page has a page number, a known reason and a known source', () => {
  for (const reason of ['blurry', 'too-small', 'unclear', 'damaged', 'too-large']) {
    assert.deepEqual(errorsAfter((doc) => { doc.unread[0].reason = reason; }), [], reason);
  }
  for (const source of ['photo', 'picture', 'pdf']) {
    assert.deepEqual(errorsAfter((doc) => { doc.unread[0].source = source; }), [], source);
  }
  refused((doc) => { doc.unread[0].reason = 'dark'; }, /'reason' is 'dark', not one of/);
  refused((doc) => { delete doc.unread[0].reason; }, /'reason' is None, not one of/);
  refused((doc) => { doc.unread[0].source = 'scan'; }, /'source' is 'scan', not one of/);
  refused((doc) => { doc.unread[0].page = 0; }, /'page' is 0, not a page number from 1/);
  refused((doc) => { doc.unread.push({ page: 3, reason: 'unclear' }); }, /page 3 is listed twice/);
});

test('a page source names a page, a file and the place in that file', () => {
  refused((doc) => { doc.pages[0].file = ''; }, /page source 0: no 'file'/);
  refused((doc) => { doc.pages[0].place = 0; }, /page source 0: 'place' is 0, not a place from 1/);
  refused((doc) => { doc.pages[1].page = 1; }, /page source 1: page 1 is listed twice/);
});

test('a result with no records is valid only if it lists an unread page', () => {
  const unread = [{ page: 1, reason: 'too-small' }];
  const none = ['the lean file holds no records and lists no unread page'];
  assert.deepEqual(lean.errors({ sheets: [], unread }), []);
  assert.deepEqual(lean.errors({ sheets: [{ id: 's1' }], unread }), []);
  assert.deepEqual(lean.errors({ sheets: [] }), none);
  assert.deepEqual(lean.errors({ sheets: [], unread: [] }), none);
  assert.deepEqual(lean.errors({ sheets: [{ id: 's1', notes: ['Only a tip.'] }] }), none);
});

test('the contract tells the model to list a page it cannot read and to write nothing for it', () => {
  const text = lean.CONTRACT.replace(/\s+/g, ' ');
  assert.match(text, /A page you cannot read goes in `unread` with its page number and its reason/);
  assert.match(text, /Write nothing else for that page/);
  assert.match(text, /Give only `blurry`, `too-small` or `unclear`, and no `source`/);
  for (const name of ['part', 'parts', 'pair', 'pairKey', 'unread', 'pages']) {
    assert.ok(text.includes(`\`${name}\``), name);
  }
});
