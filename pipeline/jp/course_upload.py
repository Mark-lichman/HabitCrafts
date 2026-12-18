"""Course upload: the course folder -> the learner's account (plan
2026-11-30-learning-mastery-build, Task 19, D4).

The app loads an account's own course from the signed-in account, never from the repo
(lib/quiet_room/course_source.dart). This uploads the course folder (common.COURSE_DIR):

- `jp_lessons.json` and `jp_grammar.json` to Storage at `users/<uid>/course/<name>`,
- the lean records `jp_lessons_lean.json` beside them, when the folder holds them (plan
  2026-12-16-lessons-and-learning-tree, Task 3, lean.py),
- each picture `img/<file>.webp` to `users/<uid>/course/img/<file>.webp`,
- then the manifest, the Firestore document `users/<uid>/jp_course/manifest`: a sha256 per
  file (`files`) and per picture (`pictures`), and `publishedAt`.

The manifest goes last, so a phone that reads it finds every file it names. Only files
whose hash differs from the account's current manifest are sent again, and the app
downloads only those. Item ids stay the same: a word's id is its picture stem, and the
words file keeps its `image` paths, whose file name the app reads.

The upload refuses a folder that lacks either course file, or a word whose picture is not
in img/: the app would show a blank card. A lean file is optional, as an older course has
none, but one that fails lean.errors() is refused before any write. What lean.warnings()
names is printed, and the upload goes on.
Run it through publish.py (`--upload <uid>`) or on its own:
python course_upload.py <uid> [--bucket <bucket>]. The steps Mark runs are in
docs/runbooks/course-material-upload.md.

With --sample <sampleId> it uploads a folder as a sample instead (plan 2026-12-11-onboarding,
Task 8): to Storage `samples/jp/<sampleId>/` with its own manifest file, then a row in
`samples/jp/index.json`. See upload_sample().
"""

from __future__ import annotations

import hashlib
import json
import re
from datetime import datetime, timezone
from pathlib import Path
from typing import Protocol

import lean
from common import COURSE_DIR

COURSE_FILES = ("jp_lessons.json", "jp_grammar.json")
# Files the upload sends beside the course files when the folder holds them.
OPTIONAL_FILES = (lean.LEAN_FILE,)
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
    course files, the lean file when there is one, then each picture as `img/<file>`.
    Refuses a folder the app cannot open, and lean records that fail lean.errors()."""
    missing = [n for n in COURSE_FILES if not (course_dir / n).is_file()]
    if missing:
        raise CourseRefused(f"{course_dir}: no {', '.join(missing)}")
    paths = {n: course_dir / n for n in COURSE_FILES}
    paths.update({n: course_dir / n for n in OPTIONAL_FILES if (course_dir / n).is_file()})
    pictures = course_dir / PICTURES
    if pictures.is_dir():
        for p in sorted(pictures.glob("*.webp")):
            paths[f"{PICTURES}/{p.name}"] = p
    words = json.loads(paths["jp_lessons.json"].read_text(encoding="utf-8"))
    named = [w for lesson in words.get("lessons", []) for w in lesson.get("items", [])]
    if lean.LEAN_FILE in paths:
        try:
            records = lean.load(paths[lean.LEAN_FILE])
        except lean.LeanRefused as e:
            raise CourseRefused(str(e)) from e
        bad = lean.errors(records)
        if bad:
            raise CourseRefused(f"{course_dir}: {lean.LEAN_FILE} is not valid lean records: "
                                f"{bad[:5]}{' ...' if len(bad) > 5 else ''}")
        # A warning names a try that may give its answer away; it never stops the upload.
        for warning in lean.warnings(records):
            print(f"{lean.LEAN_FILE}: warning: {warning}")
        named += [i for s in records["sheets"] for i in s.get("items", [])]
    lacking = sorted({
        f"{PICTURES}/{Path(w['image']).name}" for w in named if w.get("image")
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


# Samples (plan 2026-12-11-onboarding, Task 8, D7). A sample is a course folder that any
# signed-in learner may add as material. It sits in Storage, never under an account:
#
# - its files at `samples/jp/<sampleId>/`, laid out as an account's `course/` folder,
# - its manifest at `samples/jp/<sampleId>/manifest.json`, with the course manifest's keys,
# - and `samples/jp/index.json`, which lists each sample's `id`, `title` and `sheetCount`.
#
# The storage rules let a signed-in user read `samples/`, and no client write it. The
# admin SDK writes it here.

SAMPLES = "samples/jp"
SAMPLE_INDEX = f"{SAMPLES}/index.json"
SAMPLE_MANIFEST = "manifest.json"
# The id is a Storage folder and a folder on the device, so only a plain slug passes.
SAMPLE_ID = re.compile(r"[a-z0-9][a-z0-9_-]{0,63}")
JSON_TYPE = CONTENT_TYPES[".json"]


class SampleClient(Protocol):
    """The project's Storage, as the sample upload uses it."""

    def get_file(self, path: str) -> bytes | None:
        """The bytes at the Storage path [path], or None when no file is there."""

    def put_file(self, path: str, data: bytes, content_type: str) -> None:
        """Writes [data] at the Storage path [path]."""


def _json_bytes(value: dict) -> bytes:
    return (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode("utf-8")


def _read_json(client: SampleClient, path: str) -> dict | None:
    data = client.get_file(path)
    if data is None:
        return None
    try:
        value = json.loads(data.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as e:
        raise CourseRefused(f"{path} is not JSON ({e}): fix or delete it, then upload "
                            "again") from e
    if not isinstance(value, dict):
        raise CourseRefused(f"{path} is not a JSON object")
    return value


def upload_sample(course_dir: Path, sample_id: str, title: str, client: SampleClient,
                  sheets: int = 1, now: datetime | None = None) -> dict:
    """Uploads the course folder as the sample [sample_id]: the changed files, then the
    sample's manifest, then the index with this sample's row added or replaced. Returns
    what it did: the paths sent, how many were unchanged, the manifest and the index."""
    if not SAMPLE_ID.fullmatch(sample_id or ""):
        raise CourseRefused(f"not a sample id (a-z, 0-9, - and _, up to 64): {sample_id!r}")
    if not title or not title.strip():
        raise CourseRefused(f"sample {sample_id}: give it a title")
    if sheets < 1:
        raise CourseRefused(f"sample {sample_id}: a sample holds at least one sheet")
    paths = course_paths(course_dir)
    folder = f"{SAMPLES}/{sample_id}"
    # Read and check both before any write, so a broken index stops the upload untouched.
    index = _read_json(client, SAMPLE_INDEX) or {}
    listed = index.get("samples", [])
    if not isinstance(listed, list) or not all(isinstance(r, dict) for r in listed):
        raise CourseRefused(f"{SAMPLE_INDEX} has a samples value that is not a list of "
                            "rows: fix or delete it, then upload again")
    rows = [r for r in listed if r.get("id") != sample_id]
    have = _hashes(_read_json(client, f"{folder}/{SAMPLE_MANIFEST}"))
    manifest = build_manifest(paths)
    want = _hashes(manifest)
    sent = []
    for key, path in paths.items():
        if have.get(key) == want[key]:
            continue
        client.put_file(f"{folder}/{key}", path.read_bytes(),
                        CONTENT_TYPES.get(path.suffix, "application/octet-stream"))
        sent.append(key)
    stamp = (now or datetime.now(timezone.utc)).isoformat()
    published = {**manifest, "publishedAt": stamp}
    client.put_file(f"{folder}/{SAMPLE_MANIFEST}", _json_bytes(published), JSON_TYPE)
    rows.append({"id": sample_id, "title": title.strip(), "sheetCount": sheets})
    index = {**index, "samples": sorted(rows, key=lambda r: str(r.get("id"))),
             "updatedAt": stamp}
    client.put_file(SAMPLE_INDEX, _json_bytes(index), JSON_TYPE)
    print(f"uploaded {len(sent)} of {len(paths)} files to {folder}/ "
          f"({len(paths) - len(sent)} unchanged), then its manifest and {SAMPLE_INDEX}")
    return {"sent": sent, "unchanged": len(paths) - len(sent), "manifest": published,
            "index": index}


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


class FirebaseSampleClient:
    """The project's Storage through the admin SDK, for a sample upload. It signs in as
    FirebaseCourseClient does, and touches no Firestore document."""

    def __init__(self, bucket: str | None = None):
        import os

        import firebase_admin  # Installed by the operator, not by CI (see the runbook).
        from firebase_admin import credentials, storage

        bucket = bucket or os.environ.get("JP_COURSE_BUCKET")
        if not bucket:
            raise CourseRefused("name the Storage bucket: --bucket or JP_COURSE_BUCKET")
        if not firebase_admin._apps:
            firebase_admin.initialize_app(credentials.ApplicationDefault(),
                                          {"storageBucket": bucket})
        self._bucket = storage.bucket(bucket)

    def get_file(self, path: str) -> bytes | None:
        blob = self._bucket.blob(path)
        return blob.download_as_bytes() if blob.exists() else None

    def put_file(self, path: str, data: bytes, content_type: str) -> None:
        self._bucket.blob(path).upload_from_string(data, content_type=content_type)


def main(argv: list[str] | None = None) -> int:
    import argparse

    ap = argparse.ArgumentParser(
        description="Upload the course folder to an account, or a folder as a sample.")
    ap.add_argument("uid", nargs="?", help="the account's Firebase uid")
    ap.add_argument("--sample", metavar="SAMPLE_ID",
                    help="upload --course-dir as this sample under samples/jp/, not to an "
                         "account")
    ap.add_argument("--title", help="the sample's title in samples/jp/index.json")
    ap.add_argument("--sheets", type=int, default=1,
                    help="how many sheets the sample holds (default: 1)")
    ap.add_argument("--bucket", help="the Storage bucket (default: JP_COURSE_BUCKET)")
    ap.add_argument("--course-dir", type=Path,
                    help="the course folder (default: JP_COURSE_DIR; a sample must name it)")
    args = ap.parse_args(argv)
    if args.sample is not None:
        if args.uid:
            ap.error("give a uid or --sample, not both")
        if not args.title or args.course_dir is None:
            ap.error("--sample needs --title and --course-dir")
        upload_sample(args.course_dir, args.sample, args.title,
                      FirebaseSampleClient(args.bucket), sheets=args.sheets)
        return 0
    if not args.uid:
        ap.error("give the account's uid, or --sample")
    upload(args.course_dir or COURSE_DIR, args.uid, FirebaseCourseClient(args.bucket))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
