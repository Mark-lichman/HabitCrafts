---
name: architecture-docs-state-19-routes-while-nav-registers-37
description: Three architecture docs repeat a route count that nav.dart no longer matches
metadata:
  type: project
  keywords: [route count, 19 routes, nav.dart, FFRoute, architecture docs, snapshot count, doc drift, 03-navigation, module map]
  provenance: code-verified
  slug: architecture-docs-state-19-routes-while-nav-registers-37
  phase: 3
  tags: [docs, drift, snapshot-count]
  created: 2026-11-21
---

`docs/architecture/03-navigation.md`, `docs/architecture/02-module-map.md` and `docs/architecture/README.md` state a route count ("19 routes").
The real list is the `FFRoute(` entries in `lib/flutter_flow/nav/nav.dart`, and it keeps growing: 37 at the phase 3 integration tip, 50 on main on 2026-12-23 (snapshots, not facts to copy).
The count was already wrong before the web sync plan, when the Quiet Room routes landed. Phase 3 added one more (Devices).

A phase-close audit noted this and no task owned it. It is a snapshot member count that rots silently.
Rule: a doc should name the file that holds the list, not repeat how many entries it has. See [[lesson-doc-must-hold-no-bare-counts]].
If a count must stay, add a test or script that reads `nav.dart` and compares.

Locate: the opening line of `docs/architecture/03-navigation.md`, the `nav/nav.dart` node of the `02-module-map.md` diagram, and the 03 link and summary line in `docs/architecture/README.md`. Verify still present before acting: Grep `19 routes` in `docs/architecture` and count `FFRoute(` in `nav.dart`.

> archived 2026-12-26: resolved — moved to archive
