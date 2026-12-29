---
name: an-optional-card-callback-that-falls-back-to-a-sibling-callback-keeps-every-test-green-when-the-panel-wiring-line-is-dropped
description: A card callback that falls back to a sibling when null hides a dropped panel wiring line from card tests
metadata:
  type: project
  keywords: [optional callback fallback, TonightCard, TonightPanel, onOpenNoSheet, onOpenTree, wiring test, stub callback, dropped wiring, widget test seam, no-goal account]
  provenance: agent-unverified
  slug: an-optional-card-callback-that-falls-back-to-a-sibling-callback-keeps-every-test-green-when-the-panel-wiring-line-is-dropped
  phase: 4
  tags: [war, testing, pattern, widget]
  created: 2026-12-29
---

Pattern from plan two-trees-and-design-gaps, phase 4, task 4.1. Audit finding resolved in a fix round before land, recorded as pattern, not live instance.

A card took a new optional callback, and the card used `callback ?? olderCallback`. The card tests passed a stub for the new callback. A direct test called the opener function.
Nothing tested the one line where the panel hands the real opener to the card. If a later edit drops that line, the card falls back to the older callback. The old wrong behavior returns, and every test stays green.
Here the old behavior sent a no-goal account to the Goals tab, which was the carried defect the task fixed.

Two audit seats found it at the first pin. The fix round added a test that pumps the panel and taps the card, so the join is covered.

Rule: when a new optional parameter falls back to an older one, add one test that pumps the owner of the join (the panel) and taps through. A stub on the card cannot see the join.
Also search for the same shape: a `??` between two callbacks on a widget the plan only half-migrates.
