---
name: a-retried-pick-step-re-empties-the-record-and-loses-new-answers
description: A destructive pick step that a retry repeats must run once per pick, as the applied flag now does
metadata:
  type: project
  keywords: [retry idempotence, _takeOver, _empty, keepLocal, startFresh, sync.owner, _choice, _applied, JpSyncHost, destructive step repeated, resume retry]
  provenance: code-verified
  slug: a-retried-pick-step-re-empties-the-record-and-loses-new-answers
  phase: 4
  tags: [jp-sync, task-6, audit-finding, resolved, retry]
  created: 2026-11-21
---

**RESOLVED (instance), kept as concept anchor.**

Rule: a step a retry repeats must not destroy what its first run saved. Guard a destructive step with a flag so a retry repeats only the step that failed.

Why: in `_takeOver` (`lib/components/pages/quiet_room_mastery/jp_sync_host_service.dart`), the keepLocal and startFresh arms once called `_empty` on every run. If the owner write threw, the next resume repeated the arm and wiped answers recorded in between. The session flag `_applied` now guards both arms, and `_setUid` resets it.

How to apply: one small gap is still open. The keepLocal arm reads `exportLog` and then calls `_empty` as two separate calls outside the store's write chain, so an answer that lands between them is lost. Verify still present before acting.

Related: [[web-sign-out-and-phone-account-switch-edges-await-an-operator-decision]], [[a-join-of-two-records-must-read-and-write-on-the-store-write-chain]].
