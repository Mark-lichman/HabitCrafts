---
name: a-text-button-child-with-an-explicit-text-color-ignores-the-disabled-foreground-color
description: An explicit color on a button's Text child beats disabledForegroundColor, so a disabled link looks enabled
metadata:
  type: project
  keywords: [TextButton, disabledForegroundColor, foregroundColor, textStyle, styleFrom, QrQuietLink, disabled state, Text color, shared control]
  provenance: code-verified
  slug: a-text-button-child-with-an-explicit-text-color-ignores-the-disabled-foreground-color
  phase: 2
  tags: [flutter, widget, quiet-room, pattern]
  created: 2026-12-10
---

The first `QrQuietLink` set `disabledForegroundColor: t.inkSubtle` and gave its `Text` child an explicit `color: t.inkMuted`. A `Text` color wins over the foreground the button resolves. A link with a null `onPressed` drew as enabled.
No screen showed it, because every use passed a callback. The control is shared, so Task 6 and Task 8 would have hit it.
The audit fix moved the size, weight and underline into `TextButton.styleFrom(textStyle: ...)` and left `child: Text(label)` unstyled, with a code comment saying why. The primary and secondary buttons already used that shape.

Rule: style a Material button through `styleFrom`, not through its child `Text`. Add a disabled-state color assertion to the control's test.

Verify still present before acting: read `QrQuietLink` in `lib/quiet_room/quiet_room_controls.dart` @ phase 2 (lines 90-119, `textStyle:` with `child: Text(label)`), at the landed tip cbca8c0 (rung 2). Whether the disabled-color test assertion landed was not read.
