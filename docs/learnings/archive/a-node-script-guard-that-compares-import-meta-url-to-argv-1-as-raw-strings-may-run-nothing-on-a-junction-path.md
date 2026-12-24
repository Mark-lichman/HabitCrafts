---
name: a-node-script-guard-that-compares-import-meta-url-to-argv-1-as-raw-strings-may-run-nothing-on-a-junction-path
description: "Hypothesis, an ESM main-module guard that compares raw path strings may print nothing when the path crosses a junction."
metadata:
  type: project
  keywords: [import.meta.url, process.argv, main module guard, ESM, realpathSync, pathToFileURL, junction, symlink, silent script, migrate_practice_days, isEntryScript, Windows drive letter]
  provenance: agent-unverified
  slug: a-node-script-guard-that-compares-import-meta-url-to-argv-1-as-raw-strings-may-run-nothing-on-a-junction-path
  phase: 4
  tags: [node, scripts, windows, hypothesis, lessons-and-learning-tree]
  created: 2026-12-18
---

Hypothesis, not run: the audit of Task 14 said an entry guard written as `fileURLToPath(import.meta.url) === process.argv[1]` compares two different forms. The auditor says Node builds `import.meta.url` from the realpath of the entry, and `process.argv[1]` is only resolved. A path through a junction or symlink, or a different drive-letter case, would differ. Then `main` never runs, with no output and no error. The auditor did not run the script, so the cause has no primary evidence.

The audit finding resolved in a fix round before land, so this is recorded as a pattern, not a live instance. The fix is `isEntryScript(entryPath, moduleUrl)` in `tool/migrate_practice_days.mjs`. It returns `pathToFileURL(realpathSync(entryPath)).href === moduleUrl`, and false on a missing path. A one-off operator script that prints nothing is worst case, because the operator cannot tell a dry run with no changes from a guard that never fired.
Rule: guard a Node script's main block with a realpath compare, and export the guard so a test can call it. Verify still present before acting: Grep `isEntryScript` in `tool/migrate_practice_days.mjs`.

Grounding: read on the `_refinery` worktree of this run, branch ref `045e9b0`, the source tree of the landed tip `e2ca5a0` (rung 2). The cause claim stays unverified.

> archived 2026-12-23: resolved — moved to archive
