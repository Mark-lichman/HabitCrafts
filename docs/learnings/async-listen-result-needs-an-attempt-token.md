---
name: async-listen-result-needs-an-attempt-token
description: A speech listen that finishes after Next or Stop must be dropped with an attempt token; the vocabulary drill still lacks one
metadata:
  type: project
  provenance: code-verified
  keywords: [listenOnce, attempt token, stale result, speak drill, quiet_room_practice_widget]
---

**RESOLVED (instance), kept as concept anchor.**

A speech listen that finishes after Next or Stop must be dropped. Bump an int attempt token on each listen and on Stop, drop any result whose token is stale, guard the `finally` with the same check, and ignore Next while listening. Without it, a late result lands on the wrong sentence.

Fixed in both drills. The vocabulary drill (`quiet_room_practice_widget.dart`) now has `_attempt`, checks `attempt != _attempt` around `listenOnce`, bumps it on stop, and disables Next while `_listening`.

How to apply: give any new async listen or record call the same token before it ships.
