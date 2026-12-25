---
name: an-import-counter-that-resolves-only-package-and-relative-uris-misses-the-slash-rooted-flutterflow-form-so-its-baseline-reads-low
description: "A screen-imports counter that skipped the slash-rooted import form read 32 where the tree held 175."
metadata:
  type: project
  keywords: [import counter, slash-rooted import, flutterflow import, screen-imports, ratchet baseline, undercount, one_way, S13]
  provenance: agent-unverified
  slug: an-import-counter-that-resolves-only-package-and-relative-uris-misses-the-slash-rooted-flutterflow-form-so-its-baseline-reads-low
  phase: 1
  tags: [standards-enforcement, counter, ratchet]
  created: 2026-12-25
---

FlutterFlow files import with a leading slash, for example `import '/components/pages/quiet_room_x/x_widget.dart';`.
That form resolves from the `lib/` root.
The first S13 `screen-imports` counter handled only `package:` and relative URIs.
It joined the slash form onto the importing file's own folder, so it never matched a screen folder.
It reported 32 sites. The tree held about 175 (143 slash form, 32 relative form).
Task 7 would have recorded 32 as the ratchet baseline, and a new slash-form import would have passed CI.
No fixture used the slash form, so no test could fail.

A fix round added a `lib`-root mapping for a leading slash and fixtures for both forms.
The gate-audit at the integrated tip shows `screen-imports 175` in the counts check.
Audit finding resolved in a fix round before land, recorded as pattern, not live instance.

What to do next time:
- Give any import-resolving counter a fixture for each import form the tree uses.
- Check the counter against an independent line scan of the real tree before a baseline is recorded. Task 4 added that oracle test.
- Do not copy a count from a worker report into a baseline. Re-measure at the baseline task's own base.
- The oracle test asserts both import forms still exist in the tree. It goes red when a follow-up plan removes the last import of one form. Relax it in that plan.

Provenance note: referents were not read at the landed tip. The cwd HEAD was a different branch. The refinery worktree entry for this run had HEAD equal to the tip, but its directory was already reaped. Facts rest on the pinned gate-audit verdicts at auditSha b9fd6ce3. Verify `tool/standards/one_way.dart` before acting.
