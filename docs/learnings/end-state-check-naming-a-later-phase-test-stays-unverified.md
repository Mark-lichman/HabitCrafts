---
name: end-state-check-naming-a-later-phase-test-stays-unverified
description: End state 8 check chains a Phase 3 test with an and-and, so the phase 2 half never runs
metadata:
  type: project
  keywords: [End state 8, web_auth_test.dart, endstate-2-5, short-circuit, unverified, plan check, Task 8, deleteAllUserData, PIN-14, phase end-state audit, later task, deps chain, extract.test.js, sheet_eval.py, held phase]
  provenance: code-verified
  slug: end-state-check-naming-a-later-phase-test-stays-unverified
  phase: 2
  tags: [plan-mismatch, end-state, war, jp-sync]
  created: 2026-11-19
---

Rule: when a plan's end-state row chains tests from two phases with `&&`, split its check per phase, or run the earlier half first and join with `;`. Treat the row as open until the later task lands.

Example: jp-web-sync End state 8 ran `flutter test --platform chrome test/web_auth_test.dart && npm --prefix firebase/rules-tests test`. Task 8 (phase 3) owned `test/web_auth_test.dart`. At the phase 2 tip the first command failed with "File not found", and the `&&` skipped the rules half, which was green on its own. Every gate-audit attested the row `unverified` and raised a Nit.

The shape recurred in four later runs: jp-web-sync phase 3, sheet-upload-and-extraction phase 1, and navigation-and-journeys phases 1 and 7. A task held in the same phase leaves its half open just as a later phase does. Each time the row reads `unverified`, never `unmet`, and the repeated Nits are noise once the owner is known.

Closed instance: `test/web_auth_test.dart`, `test/jp_sync_host_test.dart` and `firebase/rules-tests/delete_cascade.test.js` all exist on main now.

Related: [[flutter-chrome-platform-tests-fail-to-connect-on-the-dev-machine-and-ci-skips-them]], [[audit-tamper-escalates-pinned-audits-when-cwd-has-no-git-dir]].
