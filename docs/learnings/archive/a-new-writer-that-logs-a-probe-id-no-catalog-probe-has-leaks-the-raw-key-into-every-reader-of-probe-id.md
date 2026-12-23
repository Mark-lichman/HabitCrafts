---
name: a-new-writer-that-logs-a-probe-id-no-catalog-probe-has-leaks-the-raw-key-into-every-reader-of-probe-id
description: "The lesson session logs try keys as probe ids, so the item history row showed pickMeaning:w1:0 until a late fix."
metadata:
  type: project
  keywords: [probeId, probeLabel, historyProbeLabel, item detail history, lesson try key, Source.lesson, raw key leak, reader of writer field, late fix, p2-latefix-1]
  provenance: code-verified
  slug: a-new-writer-that-logs-a-probe-id-no-catalog-probe-has-leaks-the-raw-key-into-every-reader-of-probe-id
  phase: 2
  tags: [cascading-impact, pattern, lessons-and-learning-tree]
  created: 2026-12-17
---

Task 8 logs `probeId: t.key`, which reads `kind:itemId:index` (for example `pickMeaning:w1:0`). Every earlier writer logged a real catalog probe id.

`probeLabel` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart` returns the raw id when the item has no such probe. A learner who opened an item after a lesson read `Right · pickMeaning:w1:0`.

The item page file belonged to a later task, so the fix rode a late-fix pass. `historyProbeLabel` now returns "in a lesson" for `Source.lesson` and "lesson repeat" for `Source.lessonRepeat`. Other sources still use `probeLabel`.

Rule: when a new writer puts a new shape in an existing field, grep every reader of that field, including files owned by later tasks. The switch over `Source` has no default arm, so a new source breaks the build until someone names it.

Left open: a lesson row with `lookedAtLesson` reads "looked at the sheet" although the learner opened the rule card.

Verify still present before acting: Grep `historyProbeLabel` in `lib/components/pages/quiet_room_mastery/item_detail_widget.dart` (found at phase 2, landed tip 5933caa).

> archived 2026-12-23: resolved — moved to archive
