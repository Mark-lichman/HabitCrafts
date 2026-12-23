// The lean contract's checks, ported from pipeline/jp/lean.py (plan
// 2026-12-16-sheet-upload-and-extraction, Task 2, D10, PIN-10).
//
// The extraction function validates the model's output with errors() before
// it writes anything. lean.py stays the source: its module docstring is the
// one place the contract's fields and values are written down. This file
// ports its rules (errors() and warnings()) with the helpers they call, from
// common.py and ruby.py, and gives the same messages word for word.
// pipeline/jp/tests/fixtures/lean_cases.json binds the two: lean.test.js and
// pipeline/jp/tests/test_lean_cases.py both read it, and each case names the
// exact errors and warnings both validators give.
//
// CONTRACT is the docstring's contract text, which the model reads beside
// prompt.md. The function deploys this folder alone, so it cannot read
// lean.py at run time. lean.test.js fails when the two texts differ.
//
// One known gap: JSON.parse reads 1.0 as 1, so a whole number written with a
// decimal point passes here as a count, where Python refuses it as a float.
// No shared case holds one.
//
// No import: plain `node --test` runs the tests with no install (PIN-16).
'use strict';

const LEAN_FILE = 'jp_lessons_lean.json';
const SPEAKERS = ['staff', 'you'];
// Marks an item's kana may print beside its kana: the slot mark ○, the mark
// △, and the marks 。, ？, ！ and 、 (contract v2, D13).
const ITEM_MARKS = '○△。？！、';
const KANJI = 'kanji';
const FROM_VALUES = ['page', 'romaji', 'picture'];
const CLASSES = ['u-verb', 'ru-verb', 'irregular', 'i-adj', 'na-adj'];
const LABEL_DEFAULT = 1;
// The marks a sentence may end with, set aside when its tail is read.
const END_MARKS = '。、？！';

// ───────────── Python's text rules ─────────────

// The characters Python's str.isspace() accepts, so strip, split and the
// phrase test read a string as lean.py does.
const PY_SPACE = '\\t\\n\\v\\f\\r\\x1c-\\x1f \\x85\\xa0\\u1680\\u2000-\\u200a\\u2028\\u2029\\u202f\\u205f\\u3000';
const SPACE_RUN = new RegExp(`[${PY_SPACE}]+`, 'g');
const SPACE_ONE = new RegExp(`^[${PY_SPACE}]$`);
const EDGE_SPACE = new RegExp(`^[${PY_SPACE}]+|[${PY_SPACE}]+$`, 'g');

function strip(text) {
  return text.replace(EDGE_SPACE, '');
}

function isSpace(ch) {
  return SPACE_ONE.test(ch);
}

/** [text] with its phrase spaces removed (lean._squash). */
function squash(text) {
  return text.split(SPACE_RUN).join('');
}

function rstripChars(text, chars) {
  const cps = Array.from(text);
  while (cps.length && chars.includes(cps[cps.length - 1])) cps.pop();
  return cps.join('');
}

function isObject(value) {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function has(record, field) {
  return Object.prototype.hasOwnProperty.call(record, field);
}

// A character Python's repr() escapes: Unicode Other and Separator classes,
// except the ASCII space (str.isprintable).
const UNPRINTABLE = /[\p{C}\p{Z}]/u;

function reprString(s) {
  const quote = s.includes("'") && !s.includes('"') ? '"' : "'";
  let out = quote;
  for (const ch of s) {
    const cp = ch.codePointAt(0);
    if (ch === '\\') out += '\\\\';
    else if (ch === quote) out += `\\${quote}`;
    else if (ch === '\n') out += '\\n';
    else if (ch === '\r') out += '\\r';
    else if (ch === '\t') out += '\\t';
    else if (ch !== ' ' && UNPRINTABLE.test(ch)) {
      if (cp < 0x100) out += `\\x${cp.toString(16).padStart(2, '0')}`;
      else if (cp < 0x10000) out += `\\u${cp.toString(16).padStart(4, '0')}`;
      else out += `\\U${cp.toString(16).padStart(8, '0')}`;
    } else out += ch;
  }
  return out + quote;
}

function reprNumber(n) {
  if (Number.isNaN(n)) return 'nan';
  if (!Number.isFinite(n)) return n > 0 ? 'inf' : '-inf';
  // Python repr switches to exponent form when the decimal exponent is below -4 or at
  // least 16. JS String() switches below -6 or at 21, so the bounds are set here.
  const abs = Math.abs(n);
  const text = abs !== 0 && (abs < 1e-4 || abs >= 1e16) ? n.toExponential() : String(n);
  return text.replace(/e\+?(-?)(\d)$/, (_, sign, d) => `e${sign || '+'}0${d}`)
    .replace(/e\+?(-?)(\d\d+)$/, (_, sign, d) => `e${sign || '+'}${d}`);
}

/** Python's repr() of a JSON value, so a message reads as lean.py writes it. */
function repr(value) {
  if (value === null || value === undefined) return 'None';
  if (value === true) return 'True';
  if (value === false) return 'False';
  if (typeof value === 'string') return reprString(value);
  if (typeof value === 'number') return reprNumber(value);
  if (Array.isArray(value)) return `[${value.map(repr).join(', ')}]`;
  return `{${Object.keys(value).map((k) => `${repr(k)}: ${repr(value[k])}`).join(', ')}}`;
}

/** Python's str() of a JSON value: a string as it is, anything else as repr. */
function str(value) {
  return typeof value === 'string' ? value : repr(value);
}

/** Python's truth value of a JSON value. */
function truthy(value) {
  if (Array.isArray(value)) return value.length > 0;
  if (isObject(value)) return Object.keys(value).length > 0;
  return Boolean(value);
}

// ───────────── common.py and ruby.py ─────────────

const HIRAGANA = [0x3041, 0x3097];
const KATAKANA = [0x30a1, 0x30fb];
const KANA_EXTRA = new Set(Array.from('ー〜～（）()・／ 　'));

/** True if every character is kana or allowed punctuation (common.is_kana). */
function isKana(text) {
  if (!text) return false;
  for (const ch of text) {
    const cp = ch.codePointAt(0);
    const ok = (cp >= HIRAGANA[0] && cp < HIRAGANA[1])
      || (cp >= KATAKANA[0] && cp < KATAKANA[1])
      || KANA_EXTRA.has(ch);
    if (!ok) return false;
  }
  return true;
}

const KANJI_CLASS = '一-鿿々';
const RUBY = new RegExp(`([${KANJI_CLASS}]+)\\{([^{}]+)\\}`, 'g');
const BRACE = /\{[^{}]*\}/g;
const HAS_KANJI = new RegExp(`[${KANJI_CLASS}]`);
const ONE_KANJI = new RegExp(`^[${KANJI_CLASS}]$`);
const ALL_KANJI = new RegExp(`[${KANJI_CLASS}]`, 'g');

/** Every 漢字{かな} bracket replaced with its reading (ruby.kana_of). */
function kanaOf(text) {
  return text.replace(RUBY, (_, base, reading) => reading);
}

/** The text as printed, without furigana (ruby.plain_of). */
function plainOf(text) {
  return text.replace(BRACE, '');
}

function braces(text) {
  return Array.from(text.matchAll(BRACE));
}

/** The last character before [index] in [text], as Python's before[-1]. */
function lastChar(text, index) {
  const cps = Array.from(text.slice(0, index));
  return cps.length ? cps[cps.length - 1] : '';
}

/** Why [ruby] is not a valid kanji version of the hiragana [kana] (ruby.ruby_errors). */
function rubyErrors(ruby, kana) {
  const errs = [];
  for (const m of braces(ruby)) {
    const before = lastChar(ruby, m.index);
    const reading = m[0].slice(1, -1);
    if (!before || !ONE_KANJI.test(before)) {
      errs.push(`bracket ${m[0]} does not follow a kanji`);
    } else if (!reading) {
      errs.push(`bracket after ${repr(before)} has no reading`);
    } else if (HAS_KANJI.test(reading)) {
      errs.push(`reading ${m[0]} holds a kanji`);
    }
  }
  if (errs.length) return errs;
  const reading = kanaOf(ruby);
  const left = reading.match(ALL_KANJI);
  if (left) {
    errs.push(`kanji with no reading: ${repr(left.join(''))} in ${repr(ruby)}`);
  } else if (reading !== kana) {
    errs.push(`reading ${repr(reading)} is not the hiragana ${repr(kana)}`);
  }
  return errs;
}

// ───────────── checks ─────────────

function isText(value) {
  return typeof value === 'string' && strip(value) !== '';
}

function isInt(value) {
  return typeof value === 'number' && Number.isInteger(value);
}

function isNumber(value) {
  return typeof value === 'number';
}

function need(record, fields, where) {
  return fields.filter((f) => !isText(record[f])).map((f) => `${where}: no '${f}'`);
}

function list(record, field, where, errs) {
  const value = has(record, field) ? record[field] : [];
  if (!Array.isArray(value)) {
    errs.push(`${where}: '${field}' is not a list`);
    return [];
  }
  if (!value.every(isObject)) {
    errs.push(`${where}: '${field}' holds a record that is not an object`);
    return [];
  }
  return value;
}

/** [text] with its katakana folded to hiragana, so ニチ and にち compare as one. */
function hiragana(text) {
  let out = '';
  for (const ch of text) {
    out += ch >= 'ァ' && ch <= 'ヶ' ? String.fromCodePoint(ch.codePointAt(0) - 0x60) : ch;
  }
  return out;
}

function textList(record, field, where, kana = false) {
  if (!has(record, field)) return [];
  const value = record[field];
  if (!Array.isArray(value) || !value.every(isText)) {
    return [`${where}: '${field}' is not a list of text`];
  }
  if (kana) {
    return value.filter((v) => !isKana(v))
      .map((v) => `${where}: '${field}' reading ${repr(v)} is not kana`);
  }
  return [];
}

function oneOf(record, field, values, where) {
  if (has(record, field) && !values.includes(record[field])) {
    return [`${where}: '${field}' is ${repr(record[field])}, not one of ${values.join(', ')}`];
  }
  return [];
}

function pictureErrors(picture, where) {
  if (!isObject(picture)) return [`${where}: 'picture' is not an object`];
  const errs = [];
  const page = picture.page;
  if (!isInt(page) || page < 1) {
    errs.push(`${where}: picture 'page' is ${repr(page)}, not a page number from 1`);
  }
  const box = picture.box;
  if (!Array.isArray(box) || box.length !== 4
      || !box.every((v) => isNumber(v) && v >= 0 && v <= 1)) {
    errs.push(`${where}: picture 'box' is not four fractions of the page`);
  } else if (!(box[0] < box[2] && box[1] < box[3])) {
    errs.push(`${where}: picture 'box' ${str(box)} is not left, top, right, bottom`);
  }
  return errs;
}

function withoutMarks(kana) {
  return Array.from(kana).filter((ch) => !ITEM_MARKS.includes(ch)).join('');
}

function itemErrors(item, where) {
  let errs = need(item, ['kind', 'surface', 'kana', 'en'], where);
  const kana = item.kana;
  // The marks pass beside kana, never alone: the rest must still be kana.
  if (isText(kana) && !isKana(withoutMarks(kana))) {
    errs.push(`${where}: 'kana' is not kana: ${repr(kana)}`);
  }
  for (const f of ['id', 'image', 'parent']) {
    if (has(item, f) && !isText(item[f])) errs.push(`${where}: '${f}' is not text`);
  }
  errs = errs.concat(oneOf(item, 'from', FROM_VALUES, where));
  errs = errs.concat(oneOf(item, 'class', CLASSES, where));
  for (const f of ['on', 'kun', 'variants']) errs = errs.concat(textList(item, f, where, true));
  if (has(item, 'strokes') && (!isInt(item.strokes) || item.strokes < 1)) {
    errs.push(`${where}: 'strokes' is ${repr(item.strokes)}, not a count from 1`);
  }
  if (has(item, 'picture')) errs = errs.concat(pictureErrors(item.picture, where));
  // A kanji's kana is one of its readings.
  const readings = [];
  for (const f of ['on', 'kun']) {
    if (Array.isArray(item[f])) readings.push(...item[f].filter(isText));
  }
  if (item.kind === KANJI && readings.length && isText(kana)
      && !readings.map(hiragana).includes(hiragana(kana))) {
    errs.push(`${where}: kanji 'kana' ${repr(kana)} is not one of its 'on' or 'kun' readings`);
  }
  return errs;
}

/** Why a reading in braces in [text] is not one: it must follow a kanji, and be kana. */
function braceErrors(text, where) {
  const errs = [];
  for (const m of braces(text)) {
    const before = lastChar(text, m.index);
    const reading = m[0].slice(1, -1);
    if (!before || !ONE_KANJI.test(before)) {
      errs.push(`${where}: bracket ${m[0]} does not follow a kanji`);
    } else if (!reading) {
      errs.push(`${where}: bracket after ${repr(before)} has no reading`);
    } else if (HAS_KANJI.test(reading)) {
      errs.push(`${where}: reading ${m[0]} holds a kanji`);
    } else if (!isKana(reading)) {
      errs.push(`${where}: reading ${m[0]} is not kana`);
    }
  }
  return errs;
}

/** Why the example sentence [text] is not phrases with every kanji word read in braces. */
function sentenceErrors(text, where) {
  const errs = rubyErrors(text, kanaOf(text)).map((e) => `${where}: ${e}`);
  for (const m of braces(text)) {
    const reading = m[0].slice(1, -1);
    if (reading && !HAS_KANJI.test(reading) && !isKana(reading)) {
      errs.push(`${where}: reading ${m[0]} is not kana`);
    }
  }
  return errs;
}

function exampleErrors(example, where) {
  let errs = need(example, ['text', 'en'], where);
  const text = example.text;
  if (isText(text)) errs = errs.concat(sentenceErrors(text, where));
  const speaker = example.speaker;
  if (speaker !== undefined && speaker !== null && !SPEAKERS.includes(speaker)) {
    errs.push(`${where}: 'speaker' is ${repr(speaker)}, not one of ${SPEAKERS.join(', ')}`);
  }
  errs = errs.concat(oneOf(example, 'from', FROM_VALUES, where));
  if (has(example, 'wrong')) {
    const wrong = example.wrong;
    if (!isText(wrong)) {
      errs.push(`${where}: 'wrong' is not text`);
    } else {
      errs = errs.concat(sentenceErrors(wrong, `${where} wrong`));
      // The pick between the two sentences needs two sentences.
      if (isText(text) && squash(plainOf(wrong)) === squash(plainOf(text))) {
        errs.push(`${where}: 'wrong' prints the same sentence as 'text'`);
      }
    }
  }
  if (has(example, 'why') && !isText(example.why)) errs.push(`${where}: 'why' is not text`);
  return errs;
}

function labels(table, field, limit, where, errs) {
  if (!has(table, field)) return LABEL_DEFAULT;
  const n = table[field];
  if (!isInt(n) || !(n >= 1 && n < limit)) {
    errs.push(`${where}: '${field}' is ${repr(n)}, not a count from 1 that leaves a body`);
    return LABEL_DEFAULT;
  }
  return n;
}

function tableErrors(table, where) {
  const cells = table.cells;
  if (!Array.isArray(cells) || cells.length < 2
      || !cells.every((r) => Array.isArray(r) && r.every((c) => typeof c === 'string'))) {
    return [`${where}: 'cells' is not two or more rows of text`];
  }
  const width = cells[0].length;
  if (width < 2) return [`${where}: the first row has ${width} cells, a table needs two or more`];
  let errs = [];
  cells.forEach((row, r) => {
    if (row.length !== width) {
      errs.push(`${where}: row ${r} has ${row.length} cells, the first row has ${width}`);
    }
  });
  if (errs.length) return errs;
  const rows = labels(table, 'labelRows', cells.length, where, errs);
  const cols = labels(table, 'labelCols', width, where, errs);
  cells.forEach((row, r) => {
    row.forEach((cell, c) => {
      errs = errs.concat(braceErrors(cell, `${where} cell [${r}, ${c}]`));
    });
  });
  const marked = table.marked;
  if (!Array.isArray(marked)) return errs.concat([`${where}: 'marked' is not a list`]);
  const seen = new Set();
  for (const m of marked) {
    if (!Array.isArray(m) || ![2, 3].includes(m.length) || !m.slice(0, 2).every(isInt)) {
      errs.push(`${where}: mark ${repr(m)} is not a row and column pair`);
      continue;
    }
    if (m.length === 3 && !isText(m[2])) {
      errs.push(`${where}: mark ${repr(m)} has a reason that is not text`);
      continue;
    }
    const [r, c] = m;
    const key = `${r},${c}`;
    if (!(r >= 0 && r < cells.length && c >= 0 && c < width)) {
      errs.push(`${where}: mark ${str(m)} is outside the table`);
    } else if (r < rows || c < cols) {
      errs.push(`${where}: mark ${str(m)} is on a label, not a body cell`);
    } else if (!strip(cells[r][c])) {
      errs.push(`${where}: mark ${str(m)} is on an empty cell`);
    } else if (seen.has(key)) {
      errs.push(`${where}: mark ${str(m)} is listed twice`);
    }
    seen.add(key);
  }
  return errs;
}

/** Why [doc] is not a valid lean file (empty: valid). lean.errors() in Python. */
function errors(doc) {
  if (!isObject(doc)) return ['the lean file is not a JSON object'];
  const sheets = doc.sheets;
  if (!Array.isArray(sheets) || !sheets.every(isObject)) {
    return ["'sheets' is not a list of sheet records"];
  }
  let errs = [];
  const ids = new Set();
  sheets.forEach((sheet, n) => {
    const sid = sheet.id;
    const where = `sheet ${truthy(sid) ? str(sid) : n}`;
    if (!isText(sid)) errs.push(`sheet ${n}: no 'id'`);
    else if (ids.has(sid)) errs.push(`sheet id ${repr(sid)} twice`);
    else ids.add(sid);
    errs = errs.concat(textList(sheet, 'notes', where));
    list(sheet, 'items', where, errs).forEach((item, k) => {
      errs = errs.concat(itemErrors(item, `${where} item ${k}`));
    });
    list(sheet, 'examples', where, errs).forEach((example, k) => {
      errs = errs.concat(exampleErrors(example, `${where} example ${k}`));
    });
    list(sheet, 'patterns', where, errs).forEach((pattern, k) => {
      errs = errs.concat(need(pattern, ['pattern', 'explain', 'key'], `${where} pattern ${k}`));
      errs = errs.concat(textList(pattern, 'keys', `${where} pattern ${k}`));
    });
    list(sheet, 'tables', where, errs).forEach((table, k) => {
      errs = errs.concat(tableErrors(table, `${where} table ${k}`));
    });
  });
  return errs;
}

/** True if [key] is the whole last phrase or phrases of [sentence], end marks aside. */
function fixedTail(sentence, key) {
  const body = rstripChars(sentence, END_MARKS);
  if (!key || !body.endsWith(key)) return false;
  const before = body.slice(0, body.length - key.length);
  return !before || isSpace(lastChar(before, before.length));
}

// What a count check compares, in order: the count's field, its name in a warning, and how
// many of it a sheet record holds (plan 2026-12-19-navigation-and-journeys, Task 20).
const COUNTED = [
  ['items', 'items', (sheet) => (sheet.items || []).length],
  ['examples', 'examples', (sheet) => (sheet.examples || []).length],
  ['tableRows', 'table rows', (sheet) => (sheet.tables || []).reduce((n, t) => n + t.cells.length, 0)],
];
// The start of every count check warning, which the app reads.
const COUNT_GAP = 'count gap:';

/** Where a sheet prints more than its record in the valid lean records [doc] holds.
 * [counts] holds, per sheet record and in sheet order, what the count-only model call read
 * on the pages: {items, examples, tableRows}. Table rows are every row of every table, label
 * rows included. A count that is not a whole number from 0 is skipped, as is a sheet with no
 * count. lean.count_gaps() in Python. */
function countGaps(doc, counts) {
  if (!Array.isArray(counts)) return [];
  const found = [];
  const sheets = doc.sheets || [];
  for (let n = 0; n < Math.min(sheets.length, counts.length); n += 1) {
    const sheet = sheets[n];
    const count = counts[n];
    if (!isObject(count)) continue;
    for (const [field, name, heldOf] of COUNTED) {
      const printed = count[field];
      if (!isInt(printed) || printed < 0) continue;
      const held = heldOf(sheet);
      if (printed > held) {
        found.push(`${COUNT_GAP} sheet ${sheet.id} ${name}: the sheet prints ${printed}, `
          + `the record holds ${held}`);
      }
    }
  }
  return found;
}

/** What in the valid lean records [doc] would make a try give its answer away, or may be
 * missing from them. A warning never refuses the records. With [counts], the count gaps of
 * countGaps() follow the fixed-tail warnings. lean.warnings() in Python. */
function warnings(doc, counts = null) {
  const found = [];
  for (const sheet of doc.sheets || []) {
    const printed = (sheet.examples || []).map((e) => plainOf(e.text));
    (sheet.patterns || []).forEach((pattern, k) => {
      // The key or any of its keys: the app's builder blanks each of them. It
      // blanks one key per example (_keyOf takes the first match), so a repeated
      // key adds no second blank, and the Set names it once, in first-seen order.
      for (const key of new Set([pattern.key, ...(pattern.keys || [])])) {
        const holding = printed.filter((p) => p.includes(key));
        if (holding.length && holding.every((p) => fixedTail(p, key))) {
          found.push(`sheet ${sheet.id} pattern ${k}: key ${repr(key)} is the fixed tail `
            + 'of every example, so its blank tests a fixed phrase; key the '
            + 'part the rule changes');
        }
      }
    });
  }
  return found.concat(countGaps(doc, counts));
}

// The contract text from lean.py's module docstring, from "The model copies"
// to the end of the table field, with its four-space indent kept. The model
// reads it beside prompt.md. lean.test.js checks it against lean.py.
const CONTRACT = [
  'The model copies what the page prints and invents nothing, except a picture-only cue, which',
  'the model writes and marks `from: picture` for review (D17). It writes no tiles, no choices and',
  'no flag per table cell (docs/opm-sheet-extraction.md, "Extraction test, 2026-12-16"). A lean',
  'file, `jp_lessons_lean.json`, holds one record per sheet. A field marked ? is optional, and',
  'every v2 field is optional, so a v1 record stays valid:',
  '',
  '    {"sheets": [{"id": "L02", "title": "...", "notes"?: [str],',
  '                 "items":    [{"kind", "surface", "kana", "en", "id"?, "image"?,',
  '                               "from"?, "class"?, "on"?, "kun"?, "strokes"?,',
  '                               "variants"?, "parent"?, "picture"?}],',
  '                 "examples": [{"text", "en", "speaker"?, "from"?, "wrong"?, "why"?}],',
  '                 "patterns": [{"pattern", "explain", "key", "keys"?}],',
  '                 "tables":   [{"title"?, "cells": [[str]], "labelRows"?, "labelCols"?,',
  '                               "marked": [[row, col] or [row, col, reason]]}]}]}',
  '',
  "- A sheet's `notes` are its tip boxes, each one text, in page order.",
  '- An item is a word or phrase: its kind, its surface as printed, its reading in kana and its',
  "  English. `id` and `image` join it to the course's word file and its picture, when it has one.",
  '  Its kana may also print the slot mark ○, the mark △ and the marks 。, ？, ！ and 、, so a',
  '  Phrase frame such as ○○をください keeps its form. A `phrase` item reads a closing は or へ',
  '  as wa or e, as a tile does; any other item reads as written.',
  '  - `from` says where its Japanese came from: `page` (the default: the page prints it),',
  '    `romaji` (the page prints only romaji) or `picture` (the page shows only a picture).',
  '  - `class` is a verb or adjective class: `u-verb`, `ru-verb`, `irregular`, `i-adj` or',
  '    `na-adj`.',
  '  - A `kanji` item lists its readings in `on` and `kun`, each a list of kana, and its `kana`',
  '    holds one of them (katakana and hiragana compare as one). A kanji with no `on` and no',
  '    `kun` skips that check and stays valid. `strokes` is its stroke count, a whole number of',
  '    1 or more.',
  '  - `variants` lists the sound changes of a counter or word in kana, such as ぽん and ぼん.',
  '  - `parent` is the surface of the kanji or counter the item belongs to.',
  "  - `picture` is where the sheet prints the item's picture: {\"page\": n, \"box\": [left, top,",
  '    right, bottom]}, the page numbered from 1 and the box as fractions of the page, 0 to 1,',
  '    with left before right and top before bottom.',
  '- An example is one string. Its phrases are split by spaces, and each kanji word is followed',
  '  by its reading in braces, as ruby.py writes it: `水{みず}を 飲{の}みます。`. The speaker is',
  "  `staff` or `you` when the page shows a question and its reply. `from` reads as an item's.",
  '  A correction is an example whose `text` is the corrected sentence and whose `wrong` is the',
  '  sentence the page marks wrong, written the same way. `wrong` must print a different sentence',
  "  from `text`. `why` is the page's reason.",
  '- A pattern carries its key: the particle or ending it teaches. `keys` lists the alternatives',
  '  beside `key`, such as で beside て.',
  '- A table carries its cells, row by row. The first `labelRows` rows and the first `labelCols`',
  '  columns are the labels the page prints, each 1 when not given. Each is a whole number from 1',
  '  that leaves a body: at least one row below the label rows and one column after the label',
  '  columns. A cell may hold a reading in braces after its kanji, as an example does. `marked`',
  '  lists the body cells the page marks, as [row, column], or [row, column, reason] when the',
  '  page says why. A reason is non-empty text.',
].join('\n');

module.exports = {
  CLASSES,
  CONTRACT,
  COUNT_GAP,
  FROM_VALUES,
  KANJI,
  LABEL_DEFAULT,
  LEAN_FILE,
  SPEAKERS,
  countGaps,
  errors,
  hiragana,
  isKana,
  kanaOf,
  plainOf,
  repr,
  warnings,
};
