// The role voices of an uploaded sheet (plan 2026-12-16-sheet-upload-and-extraction,
// Task 6, D6, PIN-6, End state 6).
//
// The contract the app reads (lib/quiet_room/lessons/role_audio.dart):
// - The trigger is the material users/{uid}/jp_materials/{id} becoming `ready`: the
//   learner tapped Looks right, so an item removed in review costs no voice.
// - Each example line of the sheet's lean.json renders once in its role voice
//   (ROLE_VOICES: `staff`, `you`, else `narrator`), plus a slow copy at SLOW_RATE.
// - The files sit at users/{uid}/sheets/{id}/voices/{role}-{key}.mp3, and the slow
//   copy at {role}-{key}-slow.mp3. The key (voiceKey) hashes the line as printed,
//   braces and spaces dropped (voiceText), so the app finds a line's file from the
//   text a lesson try plays. role_audio.dart computes the same key, and both tests
//   check the same literal keys.
// - A file already in Storage is never rendered again. Each render that lands adds 1
//   to `voices` on users/{uid}/jp_usage/{yyyy-mm}, which only the server writes. A
//   failed render saves nothing and counts nothing.
// - The material records `voicesStartedAt` when a run claims it, so a second delivery
//   of the trigger renders nothing, then `voices` ({rendered, cached, failed, cut})
//   and `voicesDoneAt`, or `voicesFailure: 'no-lean'` when lean.json does not read.
//   `cut` counts the voice files left unrendered: lines past MAX_VOICE_LINES, and the
//   files left when the run reaches its time budget. A line with no file plays through
//   the device's speech in the app.
// - If the material is deleted while the voices render, the run stops and deletes the
//   files it wrote.
//
// Nothing here imports an npm package at load: the trigger reads firebase-functions
// only inside the `triggers` getter, so this file's test runs with plain `node --test`
// (PIN-16). The Azure key lives only in Secret Manager (AZURE_SPEECH_KEY), as for the
// speech_functions codebase, never in the repo or the app.
'use strict';

const lean = require('./lean.js');
const { STATUS, materialPath, resultPath, usagePath } = require('./extract.js');

/** The voice of each role (D6): a man for the staff, a woman for you, a calm narrator. */
const ROLE_VOICES = Object.freeze({
  staff: 'ja-JP-KeitaNeural',
  you: 'ja-JP-NanamiNeural',
  narrator: 'ja-JP-ShioriNeural',
});
/** The slow copy's speaking rate, as an SSML prosody rate. */
const SLOW_RATE = '-30%';
const VOICE_FOLDER = 'voices';
const VOICE_TYPE = 'audio/mpeg';
const OUTPUT_FORMAT = 'audio-24khz-48kbitrate-mono-mp3';
/** The most lines one sheet renders. A longer sheet's later lines play device speech. */
const MAX_VOICE_LINES = 120;
/** A line longer than this, as printed, renders no voice. */
const MAX_LINE_CHARS = 200;
/** How long one run renders before it leaves the rest, inside TIMEOUT_SECONDS. */
const BUDGET_MS = 420 * 1000;
const TIMEOUT_SECONDS = 540;
/** How often a render the service calls busy (HTTP 429) is tried again, and the wait
 * when the service names none. */
const BUSY_RETRIES = 3;
const BUSY_WAIT_MS = 5000;

class VoiceError extends Error {
  constructor(code, message, retryAfter = null) {
    super(message);
    this.name = 'VoiceError';
    this.code = code;
    this.retryAfter = retryAfter;
  }
}

/** The role voice of a line: `staff` or `you` for a role-play line, else `narrator`. */
function roleOf(speaker) {
  return speaker === 'staff' || speaker === 'you' ? speaker : 'narrator';
}

/** The line as the key reads it: as printed (lean.plainOf), with every space dropped. The
 * app's voiceKeyText (lesson_tries.dart) reads a try's text the same way. */
function voiceText(text) {
  return lean.plainOf(String(text)).replace(/\s+/gu, '');
}

/** FNV-1a, 32 bits, over [bytes] in the given order, as 8 hex digits. */
function fnv1a(bytes) {
  let h = 0x811c9dc5;
  for (const b of bytes) {
    h ^= b;
    h = Math.imul(h, 0x01000193) >>> 0;
  }
  return h.toString(16).padStart(8, '0');
}

/** The file key of a line: FNV-1a over its UTF-8 bytes, then over them reversed, 16 hex
 * digits. role_audio.dart computes the same key. */
function voiceKey(text) {
  const bytes = [...Buffer.from(voiceText(text), 'utf8')];
  return fnv1a(bytes) + fnv1a(bytes.slice().reverse());
}

/** The Storage path of a line's voice file under the sheet, or its slow copy. */
function voicePath(uid, sheetId, role, text, slow) {
  return `users/${uid}/sheets/${sheetId}/${VOICE_FOLDER}/${role}-${voiceKey(text)}${slow ? '-slow' : ''}.mp3`;
}

/** The lines to voice: each example of each sheet, once per role voice and key, in sheet
 * order. An example with no text, or a text past MAX_LINE_CHARS, is skipped. Returns
 * { lines: [{role, text, key}], cut }, where `cut` counts the lines past MAX_VOICE_LINES. */
function voiceLines(doc) {
  const lines = [];
  const seen = new Set();
  let cut = 0;
  const sheets = doc && Array.isArray(doc.sheets) ? doc.sheets : [];
  for (const sheet of sheets) {
    if (!sheet || typeof sheet !== 'object' || !Array.isArray(sheet.examples)) continue;
    for (const e of sheet.examples) {
      if (!e || typeof e.text !== 'string') continue;
      const spoken = voiceText(e.text);
      if (!spoken || spoken.length > MAX_LINE_CHARS) continue;
      const role = roleOf(e.speaker);
      const key = voiceKey(e.text);
      if (seen.has(`${role}/${key}`)) continue;
      seen.add(`${role}/${key}`);
      if (lines.length >= MAX_VOICE_LINES) {
        cut += 1;
        continue;
      }
      lines.push({ role, text: e.text, key });
    }
  }
  return { lines, cut };
}

function escapeXml(text) {
  return text.replace(/[<>&"']/g, (c) => ({
    '<': '&lt;', '>': '&gt;', '&': '&amp;', '"': '&quot;', "'": '&apos;',
  })[c]);
}

const RUBY = /([一-鿿々〆ヶ]+)\{([^{}]+)\}/gu;

/** The SSML of a line: each kanji run with a reading in braces is read by that reading
 * (`<sub alias>`), spaces dropped, and the slow copy wrapped in a prosody rate. */
function ssml(voice, text, slow) {
  const compact = String(text).replace(/\s+/gu, '');
  let body = '';
  let at = 0;
  for (const m of compact.matchAll(RUBY)) {
    body += escapeXml(lean.plainOf(compact.slice(at, m.index)));
    body += `<sub alias="${escapeXml(m[2])}">${escapeXml(m[1])}</sub>`;
    at = m.index + m[0].length;
  }
  body += escapeXml(lean.plainOf(compact.slice(at)));
  if (slow) body = `<prosody rate="${SLOW_RATE}">${body}</prosody>`;
  return '<speak version="1.0" xmlns="http://www.w3.org/2001/10/synthesis" xml:lang="ja-JP">'
    + `<voice name="${escapeXml(voice)}">${body}</voice></speak>`;
}

/** A speech client on Azure's text to speech REST endpoint. [httpPost] is fetch or a stub. */
function azureVoice({ key, region, httpPost }) {
  return {
    async render({ voice, text, slow }) {
      let res;
      try {
        res = await httpPost(`https://${region}.tts.speech.microsoft.com/cognitiveservices/v1`, {
          method: 'POST',
          headers: {
            'Ocp-Apim-Subscription-Key': key,
            'Content-Type': 'application/ssml+xml',
            'X-Microsoft-OutputFormat': OUTPUT_FORMAT,
            'User-Agent': 'sheet-functions',
          },
          body: ssml(voice, text, slow),
        });
      } catch (err) {
        throw new VoiceError('network', `the speech call did not complete (${err.name})`);
      }
      if (res.status === 429) {
        const named = Number.parseInt((res.headers && res.headers.get('Retry-After')) || '', 10);
        throw new VoiceError('busy', 'the speech call returned HTTP 429',
          Number.isFinite(named) && named > 0 ? named : null);
      }
      if (!res.ok) throw new VoiceError('http', `the speech call returned HTTP ${res.status}`);
      const audio = Buffer.from(await res.arrayBuffer());
      if (!audio.length) throw new VoiceError('empty', 'the speech call returned no audio');
      return audio;
    },
  };
}

/** True when a material write moved a sheet to `ready`: the trigger's filter. */
function becameReady(before, after) {
  return Boolean(after) && after.kind === 'sheet' && after.status === STATUS.ready
    && !(before && before.status === STATUS.ready);
}

async function exists(ref) {
  try {
    return (await ref.get()).exists;
  } catch {
    return true;
  }
}

/**
 * Renders the role voices of the sheet [sheetId] of the account [uid].
 *
 * deps: { db, bucket, tts, now?, sleep?, budgetMs? }
 * - db: Firestore (doc(path), runTransaction(fn)), as the admin SDK gives it.
 * - bucket: the Storage bucket (file(name) with exists(), download(), save(data, opts),
 *   delete({ignoreNotFound})).
 * - tts: { render({voice, text, slow}) -> Buffer }, such as azureVoice().
 * - now: () => Date. sleep: (ms) => Promise.
 *
 * Returns { status: 'done', voices }, { status: 'failed', failure }, { status: 'gone' } when
 * the material was deleted during the run, or { status: 'skipped' }.
 */
async function renderVoices({ uid, sheetId }, deps) {
  const { db, bucket, tts } = deps;
  const now = deps.now || (() => new Date());
  const sleep = deps.sleep || ((ms) => new Promise((r) => setTimeout(r, ms)));
  const budget = deps.budgetMs === undefined ? BUDGET_MS : deps.budgetMs;
  const ref = db.doc(materialPath(uid, sheetId));

  const started = now();
  const claim = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const m = snap.exists ? snap.data() : null;
    if (!m || m.kind !== 'sheet' || m.status !== STATUS.ready || m.voicesStartedAt) return false;
    tx.update(ref, { voicesStartedAt: started });
    return true;
  });
  if (!claim) return { status: 'skipped' };

  let doc;
  try {
    const [bytes] = await bucket.file(resultPath(uid, sheetId)).download();
    doc = JSON.parse(Buffer.from(bytes).toString('utf8'));
  } catch {
    try {
      await ref.update({ voicesFailure: 'no-lean' });
    } catch {
      // The learner deleted the sheet: nothing to mark.
    }
    return { status: 'failed', failure: 'no-lean' };
  }

  const { lines, cut: cutLines } = voiceLines(doc);
  const voices = { rendered: 0, cached: 0, failed: 0, cut: cutLines * 2 };
  const written = [];
  const usageRef = db.doc(usagePath(uid, started));

  const dropWritten = () => Promise.all(written.map((name) => bucket.file(name)
    .delete({ ignoreNotFound: true }).catch(() => {})));

  for (const line of lines) {
    for (const slow of [false, true]) {
      const file = bucket.file(voicePath(uid, sheetId, line.role, line.text, slow));
      const [there] = await file.exists();
      if (there) {
        voices.cached += 1;
        continue;
      }
      if (now().getTime() - started.getTime() >= budget) {
        voices.cut += 1;
        continue;
      }
      // A sheet the learner deleted gets no further voice, and keeps none of this run's.
      if (!(await exists(ref))) {
        await dropWritten();
        return { status: 'gone' };
      }
      let audio = null;
      for (let tries = 0; ; tries++) {
        try {
          audio = await tts.render({ voice: ROLE_VOICES[line.role], text: line.text, slow });
          break;
        } catch (err) {
          if (err instanceof VoiceError && err.code === 'busy' && tries < BUSY_RETRIES) {
            await sleep(err.retryAfter ? err.retryAfter * 1000 : BUSY_WAIT_MS);
            continue;
          }
          break;
        }
      }
      if (!audio) {
        voices.failed += 1;
        continue;
      }
      await file.save(audio, {
        contentType: VOICE_TYPE,
        resumable: false,
        metadata: { cacheControl: 'private, max-age=31536000' },
      });
      written.push(file.name);
      voices.rendered += 1;
      // Each render that lands adds 1 to the month's count.
      await db.runTransaction(async (tx) => {
        const usage = await tx.get(usageRef);
        const used = (usage.exists && Number(usage.data().voices)) || 0;
        tx.set(usageRef, { voices: used + 1 }, { merge: true });
      });
    }
  }

  try {
    await ref.update({ voices, voicesDoneAt: now() });
  } catch {
    // The learner deleted the sheet after its last render: drop what this run wrote.
    await dropWritten();
    return { status: 'gone' };
  }
  return { status: 'done', voices };
}

let builtTriggers = null;

/** The deployed trigger, built on first read so the module loads with no npm package. */
function buildTriggers() {
  if (builtTriggers) return builtTriggers;
  const { onDocumentUpdated } = require('firebase-functions/v2/firestore');
  const logger = require('firebase-functions/logger');
  const { defineSecret, defineString } = require('firebase-functions/params');
  const admin = require('firebase-admin');
  if (!admin.apps.length) admin.initializeApp();
  const azureKey = defineSecret('AZURE_SPEECH_KEY');
  const azureRegion = defineString('AZURE_SPEECH_REGION');

  builtTriggers = {
    renderSheetVoices: onDocumentUpdated(
      {
        document: 'users/{uid}/jp_materials/{sheetId}',
        region: 'us-central1',
        secrets: [azureKey],
        timeoutSeconds: TIMEOUT_SECONDS,
        memory: '256MiB',
        maxInstances: 5,
      },
      async (event) => {
        const before = event.data && event.data.before && event.data.before.data();
        const after = event.data && event.data.after && event.data.after.data();
        if (!becameReady(before, after)) return;
        const { uid, sheetId } = event.params;
        const result = await renderVoices({ uid, sheetId }, {
          db: admin.firestore(),
          bucket: admin.storage().bucket(),
          tts: azureVoice({
            key: azureKey.value(),
            region: azureRegion.value(),
            // A stalled speech call aborts after 30 s, and its line fails.
            httpPost: (url, init) => fetch(url, { ...init, signal: AbortSignal.timeout(30000) }),
          }),
        });
        // The counts and the status only: never the key or the lines.
        logger.info('renderSheetVoices', { uid, sheetId, status: result.status, voices: result.voices });
      },
    ),
  };
  return builtTriggers;
}

module.exports = {
  MAX_LINE_CHARS,
  MAX_VOICE_LINES,
  ROLE_VOICES,
  SLOW_RATE,
  VOICE_FOLDER,
  VOICE_TYPE,
  VoiceError,
  azureVoice,
  becameReady,
  renderVoices,
  roleOf,
  ssml,
  voiceKey,
  voiceLines,
  voicePath,
  voiceText,
};

Object.defineProperty(module.exports, 'triggers', { enumerable: true, get: buildTriggers });
