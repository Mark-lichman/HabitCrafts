---
name: the-nav-route-comment-for-the-discuss-list-still-says-it-opens-from-todays-quiet-links-after-the-links-were-deleted
description: "Resolved in phase 8, the nav.dart Discuss list comment no longer names Today's deleted quiet links."
metadata:
  type: project
  keywords: [nav.dart, line 286, Discuss list route, quiet links, adopted-files row, stale comment, phaseClose, FlutterFlow file, comment only edit, DiscussListWidget]
  provenance: code-verified
  slug: the-nav-route-comment-for-the-discuss-list-still-says-it-opens-from-todays-quiet-links-after-the-links-were-deleted
  phase: 7
  tags: [stale-comment, navigation-and-journeys, adopted-files]
  created: 2026-12-24
---

Task 9 deleted Today's quiet links. The Discuss list now opens from Library's Practice tools and from the practice card's "Discuss with Mari (N)".

At the landed tip, `lib/flutter_flow/nav/nav.dart` line 286 still says the route opens "from Today's quiet links". Phase 7 audits rated it a Nit, once as `note` and once as `absorb` with `phaseClose`. The phase held, so no phase-close sweep ran and the comment stays.

The worker left the file on purpose: nav.dart is a FlutterFlow file with an adopted-files row in `docs/architecture/adopted-files.md`. A comment-only edit moves no route, so the row stays true. Task 13 (Phase 9) also edits nav.dart and can carry the fix.

The other claims in the same sweep were fixed in the phase. Four comments in `lib/components/pages/quiet_room_mastery/discuss_list_widget.dart` and two lines of `docs/japanese-lessons.md` no longer name the quiet links. Grep `quiet link` in `docs/japanese-lessons.md` at the tip finds line 158 ("has no quiet links") and line 169 only.

Rule: when a task deletes an entry point, grep its name across `lib`, `test` and `docs`, and list any FlutterFlow file in the plan so one task owns the comment edit.

Resolved in phase 8 (landed tip `d5b65bf`, read at the `_refinery` worktree whose branch ref equals its second parent `aec5b43`, rung 2): the comment at `lib/flutter_flow/nav/nav.dart` lines 286 to 288 now says the list opens "from Library's Practice tools and from Today's practice card". Grep `quiet links` under `lib` finds only a Today header comment that says Today has none, and one in `goal_setup_widget.dart` that means if-then buttons. The register row stayed true.

Grounding for the original note: `_refinery` worktree of the phase 7 run at landed tip fbcb622 (rung 2). Verify still present before acting: Read `lib/flutter_flow/nav/nav.dart` lines 286 to 288.

Related: [[a-rule-change-leaves-the-old-claim-in-comments-labels-docs-and-test-titles-beyond-the-task-diff]], [[a-deferral-to-a-later-task-is-lost-when-that-task-dep-fails-so-doc-and-comment-fixes-stay-stale]] and [[generated-auth-file-hand-edit-needs-an-adopted-files-row]].

> archived 2026-12-26: resolved — moved to archive
