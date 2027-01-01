---
name: a-two-pass-load-that-adds-lines-on-its-second-setstate-drops-them-on-every-reload-unless-state-keeps-the-last-extra-data
description: "A two-pass load drops its second-pass lines on each reload unless state keeps the last data."
metadata:
  type: project
  keywords: [two setState, reload flicker, line disappears, return from pushed screen, progressive load, stale while revalidate, layout jump]
  provenance: agent-unverified
  slug: a-two-pass-load-that-adds-lines-on-its-second-setstate-drops-them-on-every-reload-unless-state-keeps-the-last-extra-data
  phase: 3
  tags: [flutter, async, ui, pattern]
  created: 2026-12-31
---

A screen may show its first lines fast, then load slow data and add more lines.
A reload runs the same two steps.
If the first step computes without the slow data, it removes the added lines until the slow read ends.
The rows below them move up and then down.

Keep the last slow data in a state field.
Use that field in the first step of each load.
Check how a sibling screen holds the same data, because it may already keep the field.
A doc comment that says the second step "can only add a line" is true on the first load only.

A failed reload of the slow data can still remove the lines until the next good load.

Audit finding resolved in a fix round before land, recorded as a pattern and not as a live instance.
Two audit seats found it from reading the code, not from a run.

Related: [[a-state-reused-by-didupdatewidget-must-guard-its-own-async-write-and-a-parent-set-built-once-goes-stale]].
