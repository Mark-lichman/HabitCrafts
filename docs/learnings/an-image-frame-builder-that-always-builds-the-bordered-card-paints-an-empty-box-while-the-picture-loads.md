---
name: an-image-frame-builder-that-always-builds-the-bordered-card-paints-an-empty-box-while-the-picture-loads
description: "A frameBuilder that frames every call paints a thin empty box for a missing picture, and its placeholder must match the framed height"
metadata:
  type: project
  keywords: [frameBuilder, Image, item picture, kItemPictureFrameKey, placeholder height, errorBuilder, loading box, framed card, CoursePicture, issue 393]
  provenance: code-verified
  slug: an-image-frame-builder-that-always-builds-the-bordered-card-paints-an-empty-box-while-the-picture-loads
  phase: 2
  tags: [quiet-room, widgets, images, test-gap]
  created: 2026-12-12
---

Issue #393 put an item picture in a light framed card. The first version built the framed `Container` inside `Image.frameBuilder` on every call, including `frame == null`.

While the picture loads, the unloaded image lays out at zero width and full height. The `Container` then paints a bordered box about 16 wide by 176 tall. A word with no picture file shows that box until the load fails and `errorBuilder` replaces it. The doc said a failed picture shows nothing, and that was true only after the failure.

Fix, present at the landed tip: return a plain `SizedBox` while `frame == null`, and build the `Container` once a frame exists.

Two follow-ups:
- The placeholder height is `160 + 2 * space8`, which is 176. The framed card adds a 1 px border on each side, so it is 178. Content under the picture moves 2 px when the picture arrives. The audit asked for `+ 1` and the tip still reads `160 + 2 * QuietRoomMetrics.space8`. Treat this as a live Nit.
- A frame test that never supplies a decodable image provider passes on the loading state. To test the loaded frame, give the catalog a source that returns a `MemoryImage`. Add one case where the picture fails and `kItemPictureFrameKey` is absent.

Verify still present before acting: Grep `kItemPictureFrameKey` in `lib/components/pages/quiet_room_mastery/probe_widgets.dart` (found at line 385 @ phase 2).

Grounding: landed tip 5291fc3, read through the refinery worktree whose HEAD equals the tip (rung 2). Whether the loaded-picture tests landed was not checked.
