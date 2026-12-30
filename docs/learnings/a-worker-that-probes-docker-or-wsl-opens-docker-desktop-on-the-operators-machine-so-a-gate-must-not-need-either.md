---
name: a-worker-that-probes-docker-or-wsl-opens-docker-desktop-on-the-operators-machine-so-a-gate-must-not-need-either
description: "Two probe commands in a worker started Docker Desktop on the operator's machine unasked."
metadata:
  type: project
  keywords: [docker --version, wsl -l -v, Docker Desktop opened, Linux container, worker probe, golden Linux check, side effect, operator machine]
  provenance: agent-unverified
  slug: a-worker-that-probes-docker-or-wsl-opens-docker-desktop-on-the-operators-machine-so-a-gate-must-not-need-either
  phase: 6
  tags: [war, worker, windows, docker, two-trees-and-design-gaps]
  created: 2026-12-30
---

Fact: the seed-2 worker ran `docker --version` and `wsl -l -v` while it tried to check the pill goldens on Linux. Docker Desktop opened on the operator's machine. The operator asked about it.

Cause: the worker wanted a Linux run of a golden test. The dev machine runs Windows. Both commands can start the Docker Desktop app.

Rule: a worker should not probe for Docker or WSL on the operator's machine. If a task needs a Linux result, the plan should say so and name the way to get it, such as CI. Otherwise write the test so the OS does not matter, as the mask fix does. See [[hypothesis-pill-goldens-made-on-windows-failed-on-linux-ci-at-1-94-percent-because-the-glyph-rasterizers-differ-so-the-fix-masks-glyph-boxes]].

Evidence level: the Lead reported the two commands. I did not see the worker log.
