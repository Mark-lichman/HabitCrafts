// One-off operator script (plan 2026-12-16, Task 14, operator ruling 2026-12-17): renames the
// big goal pace field `lessonsPerWeek` to `practiceDaysPerWeek` in one account's goals at
// users/{uid}/jp_goals. The app reads no fallback from the old key, so a goal the script has not
// moved shows no pace.
//
// Run it only after the phone runs the build with the rename: an older build saves the whole
// goal document and drops `practiceDaysPerWeek` (docs/japanese-lessons.md, paragraph
// "The goal pace field" under "The daily practice"). After the phone takes that build, run it
// before saving any goal: a save on the new build rewrites the goal without `lessonsPerWeek`,
// so the script finds no pace to move.
//
// Usage, from the repo root:
//   npm install --prefix firebase/custom_cloud_functions --no-save   (once, for firebase-admin)
//   gcloud auth application-default login                            (once)
//   node tool/migrate_practice_days.mjs <uid> --project <id>            dry run: prints each change, writes nothing
//   node tool/migrate_practice_days.mjs <uid> --project <id> --apply    writes each printed change
//   --project <id> names the Firebase project. It has no default, so the script exits nonzero
//   without it and never reaches a project the operator did not name (docs/standards.md S10).
//
// It reads and writes only users/<uid>/jp_goals. The transform is the pure `migrateGoal`,
// tested in tool/migrate_practice_days.test.mjs.

import { realpathSync } from 'node:fs';
import { createRequire } from 'node:module';
import { pathToFileURL } from 'node:url';

const OLD_KEY = 'lessonsPerWeek';
const NEW_KEY = 'practiceDaysPerWeek';
const USAGE = 'usage: node tool/migrate_practice_days.mjs <uid> --project <id> [--apply]';

/// The goal document after the rename, or null when it holds no old key. A goal that already
/// holds the new key keeps that value: a build with the rename wrote it, so it is the newer one.
/// The input is never changed.
export function migrateGoal(data) {
  if (!Object.prototype.hasOwnProperty.call(data, OLD_KEY)) return null;
  const next = { ...data };
  if (!Object.prototype.hasOwnProperty.call(next, NEW_KEY)) next[NEW_KEY] = next[OLD_KEY];
  delete next[OLD_KEY];
  return next;
}

/// The one line the script prints for a goal it changes.
export function describeChange(id, before, after) {
  const old = JSON.stringify(before[OLD_KEY]);
  const now = JSON.stringify(after[NEW_KEY]);
  return `${id}: ${OLD_KEY}=${old} -> ${NEW_KEY}=${now}`;
}

/// The collection the script reads and writes for [uid].
export function goalsPath(uid) {
  return `users/${uid}/jp_goals`;
}

/// Reads the command line: one uid, `--project <id>`, and `--apply` to write. Throws on anything
/// else, and when the uid or `--project` is missing.
export function parseArgs(argv) {
  const out = { uid: null, apply: false, project: null };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--apply') {
      out.apply = true;
    } else if (a === '--project') {
      out.project = argv[++i];
      if (!out.project) throw new Error('--project needs an id');
    } else if (a.startsWith('--')) {
      throw new Error(`unknown option ${a}`);
    } else if (out.uid !== null) {
      throw new Error('give one uid only');
    } else {
      out.uid = a;
    }
  }
  if (!out.uid || out.uid.includes('/')) throw new Error(USAGE);
  if (!out.project) throw new Error(`--project is required. ${USAGE}`);
  return out;
}

async function main(argv) {
  const { uid, apply, project } = parseArgs(argv);
  const require = createRequire(new URL('../firebase/custom_cloud_functions/package.json', import.meta.url));
  const admin = require('firebase-admin');
  admin.initializeApp({ credential: admin.credential.applicationDefault(), projectId: project });
  const db = admin.firestore();

  const snap = await db.collection(goalsPath(uid)).get();
  let changed = 0;
  for (const doc of snap.docs) {
    const before = doc.data();
    const after = migrateGoal(before);
    if (after === null) continue;
    changed++;
    console.log(describeChange(doc.id, before, after));
    if (apply) await doc.ref.set(after);
  }
  const verb = apply ? 'wrote' : 'would write (dry run, add --apply to write)';
  console.log(`${goalsPath(uid)}: ${snap.size} goals, ${verb} ${changed}.`);
}

/// Whether [entryPath] (process.argv[1]) names the module at [moduleUrl]. Node builds
/// import.meta.url from the entry's realpath, but argv[1] is only resolved, so a path through
/// a junction or symlink differs as a raw string. The check compares realpath URLs instead.
/// A missing or unreadable path is not the entry.
export function isEntryScript(entryPath, moduleUrl) {
  if (!entryPath) return false;
  try {
    return pathToFileURL(realpathSync(entryPath)).href === moduleUrl;
  } catch {
    return false;
  }
}

if (isEntryScript(process.argv[1], import.meta.url)) {
  main(process.argv.slice(2)).catch((e) => {
    console.error(e.message ?? e);
    process.exit(1);
  });
}
