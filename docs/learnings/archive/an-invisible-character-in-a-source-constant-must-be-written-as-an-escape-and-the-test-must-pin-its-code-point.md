---
name: an-invisible-character-in-a-source-constant-must-be-written-as-an-escape-and-the-test-must-pin-its-code-point
description: "A raw zero-width character in a constant is unreadable and a formatter can strip it, so write the escape and pin the code point in the test"
metadata:
  type: project
  keywords: [word joiner, U+2060, zero-width, invisible character, keepBlankWhole, _kWordJoiner, escape sequence, blank line break, issue 393]
  provenance: code-verified
  slug: an-invisible-character-in-a-source-constant-must-be-written-as-an-escape-and-the-test-must-pin-its-code-point
  phase: 2
  tags: [dart, testing, pattern, quiet-room]
  created: 2026-12-12
---

`keepBlankWhole` joins the marks of a blank with a word joiner (U+2060) so the blank never breaks across a line. The first version held a raw U+2060 in `_kWordJoiner`. The test file held two more raw copies.

A reader cannot see that character. An editor or formatter that strips default-ignorable characters would turn the constant into an empty string. The test that checks a blank reads as before would then pass with both sides stripped. Only the width sweep would still fail.

Fix, present at the landed tip: write the constant as `'\u{2060}'`. The test uses the same escape and asserts `wordJoiner.runes.single == 0x2060`, so a stripped literal fails at once.

Rule: any zero-width or bidi character in source gets an escape sequence. Add one assertion on its code point in the test.

Verify still present before acting: Grep `_kWordJoiner` in `lib/components/pages/quiet_room_mastery/probe_widgets.dart` (found at line 366 @ phase 2), and `0x2060` in `test/word_card_probe_test.dart` (line 503).

Grounding: landed tip 5291fc3, read through the refinery worktree whose HEAD equals the tip (rung 2).

> archived 2026-12-23: resolved — moved to archive
