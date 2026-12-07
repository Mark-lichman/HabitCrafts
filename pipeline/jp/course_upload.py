"""Course upload: the course folder -> the learner's account (plan
2026-11-30-learning-mastery-build, Task 19, D4).

The app loads the course from the signed-in account, never from the repo
(lib/quiet_room/course_source.dart). This uploads the course folder (common.COURSE_DIR):

- `jp_lessons.json` and `jp_grammar.json` to Storage at `users/<uid>/course/<name>`,
- each picture `img/<file>.webp` to `users/<uid>/course/img/<file>.webp`,
- then the manifest, the Firestore document `users/<uid>/jp_course/manifest`: a sha256 per
  file (`files`) and per picture (`pictures`), and `publishedAt`.

The manifest goes last, so a phone that reads it finds every file it names. Only files
whose hash differs from the account's current manifest are sent again, and the app
downloads only those. Item ids stay the same: a word's id is its picture stem, and the
words file keeps its `image` paths, whose file name the app reads.

The upload refuses a folder that lacks either course file, or a word whose picture is not
in img/: the app would show a blank card. Run it through publish.py (`--upload <uid>`) or
on its own: python course_upload.py <uid> [--bucket <bucket>]. The steps Mark runs are in
docs/runbooks/course-material-upload.md.
"""

from __future__ import annotations

import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path
from typing import Protocol

from common import COURSE_DIR

COURSE_FILES = ("jp_lessons.json", "jp_grammar.json")
PICTURES = "img"
CONTENT_TYPES = {".json": "application/json; charset=utf-8", ".webp": "image/webp"}


class CourseRefused(Exception):
    """The course folder cannot be uploaded as it stands."""


class CourseClient(Protocol):
    """One project's Storage and Firestore, as the upload uses them."""

    def manifest(self, uid: str) -> dict | None:
        """The account's current manifest, or None when it has no course."""

    def put_file(self, path: str, data: bytes, content_type: str) -> None:
        """Writes [data] at the Storage path [path]."""

    def set_manifest(self, uid: str, manifest: dict) -> None:
        """Replaces the account's manifest."""


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def course_paths(course_dir: Path) -> dict[str, Path]:
    """Every file the upload sends, by its path under the account's course folder: the two
    course files, then each picture as `img/<file>`. Refuses a folder the app cannot open."""
    missing = [n for n in COURSE_FILES if not (course_dir / n).is_file()]
    if missing:
        raise CourseRefused(f"{course_dir}: no {', '.join(missing)}")
    paths = {n: course_dir / n for n in COURSE_FILES}
    pictures = course_dir / PICTURES
    if pictures.is_dir():
        for p in sorted(pictures.glob("*.webp")):
            paths[f"{PICTURES}/{p.name}"] = p
    words = json.loads(paths["jp_lessons.json"].read_text(encoding="utf-8"))
    lacking = sorted({
        f"{PICTURES}/{Path(w['image']).name}"
        for lesson in words.get("lessons", [])
        for w in lesson.get("items", [])
        if w.get("image")
    } - set(paths))
    if lacking:
        raise CourseRefused(f"{course_dir}: words name pictures that are not in "
                            f"{PICTURES}/: {lacking[:5]}{' ...' if len(lacking) > 5 else ''}")
    return paths


def build_manifest(paths: dict[str, Path]) -> dict:
    """The manifest for [paths]: a sha256 per course file and per picture file name."""
    files, pictures = {}, {}
    for key, path in paths.items():
        digest = sha256(path.read_bytes())
        if key.startswith(f"{PICTURES}/"):
            pictures[key[len(PICTURES) + 1:]] = digest
        else:
            files[key] = digest
    return {"files": files, "pictures": pictures}


def _hashes(manifest: dict | None) -> dict[str, str]:
    """The manifest's hashes keyed like course_paths()."""
    if not manifest:
        return {}
    return {**dict(manifest.get("files", {})),
            **{f"{PICTURES}/{k}": v for k, v in dict(manifest.get("pictures", {})).items()}}


def upload(course_dir: Path, uid: str, client: CourseClient,
           now: datetime | None = None) -> dict:
    """Uploads the course folder to the account [uid]: the changed files, then the manifest.
    Returns what it did: the paths sent, how many were unchanged, and the manifest."""
    if not uid or "/" in uid:
        raise CourseRefused(f"not an account uid: {uid!r}")
    paths = course_paths(course_dir)
    manifest = build_manifest(paths)
    have = _hashes(client.manifest(uid))
    want = _hashes(manifest)
    sent = []
    for key, path in paths.items():
        if have.get(key) == want[key]:
            continue
        client.put_file(f"users/{uid}/course/{key}", path.read_bytes(),
                        CONTENT_TYPES.get(path.suffix, "application/octet-stream"))
        sent.append(key)
    published = {**manifest,
                 "publishedAt": (now or datetime.now(timezone.utc)).isoformat()}
    client.set_manifest(uid, published)
    print(f"uploaded {len(sent)} of {len(paths)} files to users/{uid}/course/ "
          f"({len(paths) - len(sent)} unchanged), then the manifest")
    return {"sent": sent, "unchanged": len(paths) - len(sent), "manifest": published}


class FirebaseCourseClient:
    """The project's Storage and Firestore through the admin SDK, with the operator's
    Application Default Credentials (`gcloud auth application-default login`). The admin
    SDK skips the rules, which let a client only read these paths."""

    def __init__(self, bucket: str | None = None):
        import os

        import firebase_admin  # Installed by the operator, not by CI (see the runbook).
        from firebase_admin import credentials, firestore, storage

        bucket = bucket or os.environ.get("JP_COURSE_BUCKET")
        if not bucket:
            raise CourseRefused("name the Storage bucket: --bucket or JP_COURSE_BUCKET")
        if not firebase_admin._apps:
            firebase_admin.initialize_app(credentials.ApplicationDefault(),
                                          {"storageBucket": bucket})
        self._db = firestore.client()
        self._bucket = storage.bucket(bucket)

    def _manifest_ref(self, uid: str):
        return self._db.document(f"users/{uid}/jp_course/manifest")

    def manifest(self, uid: str) -> dict | None:
        snap = self._manifest_ref(uid).get()
        return snap.to_dict() if snap.exists else None

    def put_file(self, path: str, data: bytes, content_type: str) -> None:
        self._bucket.blob(path).upload_from_string(data, content_type=content_type)

    def set_manifest(self, uid: str, manifest: dict) -> None:
        self._manifest_ref(uid).set(manifest)


def main(argv: list[str] | None = None) -> int:
    import argparse

    ap = argparse.ArgumentParser(description="Upload the course folder to an account.")
    ap.add_argument("uid", help="the account's Firebase uid")
    ap.add_argument("--bucket", help="the Storage bucket (default: JP_COURSE_BUCKET)")
    ap.add_argument("--course-dir", type=Path, default=COURSE_DIR,
                    help="the course folder (default: JP_COURSE_DIR)")
    args = ap.parse_args(argv)
    upload(args.course_dir, args.uid, FirebaseCourseClient(args.bucket))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
