---
name: the-sign-out-guard-reads-text-so-an-aliased-or-string-hidden-sign-out-passes-and-only-an-analyzer-check-would-close-it
description: "The sign-out guard test is a text scan, so a local alias or a comment opener inside a string slips past it."
metadata:
  type: project
  keywords: [sign_out_guard_test, authManager.signOut, FirebaseAuth signOut, JpSyncHost.signOut, text guard, alias, block comment, string literal, analyzer]
  provenance: code-verified
  slug: the-sign-out-guard-reads-text-so-an-aliased-or-string-hidden-sign-out-passes-and-only-an-analyzer-check-would-close-it
  phase: 1
  tags: [auth, tests, guard]
  created: 2026-12-28
---

`test/sign_out_guard_test.dart` guards End state 4: every sign-out goes through `JpSyncHost.signOut`. It scans every Dart file under `lib/` outside `lib/auth/` with regexes.

Audit rounds widened it from the plan literal `authManager.signOut(` to cover:
- a tear-off with no bracket,
- a spaced call,
- `FirebaseAuth.instance.signOut(` and `signOutWithGoogle(` outside `lib/auth/`,
- a `/* */` block comment naming the host sign-out, which would have satisfied the owner check.

Two evasions stay open and were ruled Nit, note:
- `kBlockComment` also strips a `/*` that sits inside a string literal, up to the next `*/`, so it can hide real code.
- A local alias bound to `FirebaseAuth.instance` or `authManager` escapes every pattern.

A scan of `lib/` at the pin showed neither shape. Closing them needs an analyzer-level check, not a better regex.

Rule: treat this guard as a tripwire for a regenerated page that brings back Log Out, not as proof. A change that adds an alias for the auth object needs a human read.

Locate: `test/sign_out_guard_test.dart` (`kAuthSignOutCall`, `kDirectSignOutCall`, `kBlockComment`, `codeOnly`). Verify still present before acting. Read at the phase 1 refinery worktree, integration tip cf227f4.

Related: [[sign-out-last-sync-must-pass-the-same-owner-guard-as-every-sync-path]].
