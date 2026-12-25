---
name: a-claimed-comment-width-limit-needs-a-grep-because-dart-format-leaves-comments-alone
description: A commit that claims no comment line passes 100 columns can be wrong because dart format never reflows comments
metadata:
  promoted: dev/2026-11-30-learning-mastery@phase-1
  type: project
  keywords: [comment width, 100 columns, dart format, rewrap, long comment line, commit message claim, worker report, cosmetic nit, seed_confirm_widget.dart]
  provenance: agent-unverified
  slug: a-claimed-comment-width-limit-needs-a-grep-because-dart-format-leaves-comments-alone
  phase: 1
  tags: [dart, formatting, audit, cosmetic]
  created: 2026-12-02
---

In phase 1, the seed-13 fix commit `9eb3577` said it split a header note so no comment line runs past 100 columns.
Three audit seats read the pinned blob and each found line 21 of `lib/components/pages/quiet_room_mastery/seed_confirm_widget.dart` still near 140 columns.
The commit had moved the long run to another line and had not wrapped it. The worker report repeated the claim.
`dart format` leaves comments alone, so no gate fails on this. The defect is cosmetic and only a grep finds it.

Rule: when a commit or report claims a comment width limit, run a regex such as `^.{101,}$` on the file and trust the hit list, not the claim.
Run it after every rewrap, since a move can create a new long line.
The pinned blob outranks the worker report.

Audit finding resolved or not landed: task seed-13 held on a rebase conflict and did not land. At the phase-1 integration tip the file has no line past 100 columns, so this is recorded as a pattern, not a live instance.
Grounding: Grep on a `_refinery` worktree whose HEAD equals `e3ebc76`, the tip named in the gate-audit `auditSha` entry. The landed-tip anchor itself was unrecorded.
Phase 5 recurrence (onboarding plan): the p5-polish task wrapped three over-width comment lines in `pronunciation_service.dart` and grepped only that file. The audit seats then found the same defect in four sibling files from the same phase: a test comment, a doc line on `kRestCountLine`, an `item_detail_widget.dart` header line, and a test title string.
Each came from a ruling cite or a task cite pushed into an existing comment. A second polish pass wrapped them, and the terminal audit approved with no findings.
At the phase 5 tip a Grep of `^.{101,}$` finds no hit in those four files plus `pronunciation_service.dart`.
Rule: sweep the width grep over every file the phase touched (`git diff --name-only` against the phase base), not only the file the finding named. A sibling grep that stops at one file hides the class.
Related: [[ci-runs-dart-format-check-that-no-worker-gate-runs]], [[a-sweep-that-qualifies-a-claim-by-grepping-fixed-phrases-misses-spelling-twins-and-a-false-exclusion-reason]].

merged into [[ci-runs-dart-format-check-that-no-worker-gate-runs]]

> archived 2026-12-25: resolved — moved to archive
