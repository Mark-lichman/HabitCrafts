"""The course upload against a made-up course (plan 2026-11-30-learning-mastery-build,
Task 19, D4).

publish.py no longer writes the app's assets: it rewrites the course folder outside the
repo and uploads it to an account (course_upload.py). These cases run on the small
made-up course in tests/fixtures/course/, through a fake account that records each
Storage write and the Firestore manifest. They pin the account layout the app reads
(lib/quiet_room/course_source.dart): the files under users/<uid>/course/, pictures under
img/, the manifest last, a re-upload that sends only changed files, and the refusals.
"""

from __future__ import annotations

import json
import shutil
import sys
from datetime import datetime, timezone
from pathlib import Path

JP = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(JP))

import pytest  # noqa: E402

import course_upload  # noqa: E402
import publish  # noqa: E402
from course_upload import CourseRefused, build_manifest, course_paths, sha256, upload  # noqa: E402

COURSE = Path(__file__).parent / "fixtures" / "course"
NOW = datetime(2026, 12, 5, tzinfo=timezone.utc)


class FakeAccounts:
    """Storage and Firestore of one project, as the upload sees them."""

    def __init__(self):
        self.files: dict[str, bytes] = {}
        self.types: dict[str, str] = {}
        self.manifests: dict[str, dict] = {}
        # Every call, in order: ("put", path) or ("manifest", uid).
        self.log: list[tuple[str, str]] = []

    def manifest(self, uid):
        return self.manifests.get(uid)

    def put_file(self, path, data, content_type):
        self.files[path] = data
        self.types[path] = content_type
        self.log.append(("put", path))

    def set_manifest(self, uid, manifest):
        self.manifests[uid] = manifest
        self.log.append(("manifest", uid))


@pytest.fixture
def course(tmp_path) -> Path:
    """A copy of the made-up course, free to change."""
    return Path(shutil.copytree(COURSE, tmp_path / "course"))


def test_the_course_goes_under_the_account_with_the_manifest_last(course):
    accounts = FakeAccounts()
    result = upload(course, "alice", accounts, now=NOW)

    assert sorted(accounts.files) == [
        "users/alice/course/img/L02_00.webp",
        "users/alice/course/img/L02_01.webp",
        "users/alice/course/jp_grammar.json",
        "users/alice/course/jp_lessons.json",
    ]
    assert accounts.log[-1] == ("manifest", "alice")
    assert all(kind == "put" for kind, _ in accounts.log[:-1])
    for name in ("jp_lessons.json", "jp_grammar.json"):
        assert accounts.files[f"users/alice/course/{name}"] == (course / name).read_bytes()
    assert accounts.types["users/alice/course/jp_lessons.json"].startswith("application/json")
    assert accounts.types["users/alice/course/img/L02_00.webp"] == "image/webp"
    assert result["unchanged"] == 0


def test_the_manifest_holds_a_hash_per_file_and_per_picture(course):
    accounts = FakeAccounts()
    upload(course, "alice", accounts, now=NOW)
    manifest = accounts.manifests["alice"]
    assert manifest["files"] == {
        n: sha256((course / n).read_bytes()) for n in ("jp_lessons.json", "jp_grammar.json")}
    assert manifest["pictures"] == {
        p.name: sha256(p.read_bytes()) for p in (course / "img").glob("*.webp")}
    assert manifest["publishedAt"] == NOW.isoformat()
    assert set(manifest) - {"publishedAt"} == {"files", "pictures"}


def test_item_ids_stay_the_picture_stems(course):
    # The app keys a word by its picture stem, so every picture a word names is uploaded
    # under that stem, and the words file goes up unchanged.
    accounts = FakeAccounts()
    upload(course, "alice", accounts, now=NOW)
    words = json.loads(accounts.files["users/alice/course/jp_lessons.json"])
    for w in (w for l in words["lessons"] for w in l["items"] if w.get("image")):
        stem = Path(w["image"]).stem
        assert stem == w["id"]
        assert f"{stem}.webp" in accounts.manifests["alice"]["pictures"]


def test_a_second_upload_sends_only_the_changed_files(course):
    accounts = FakeAccounts()
    upload(course, "alice", accounts, now=NOW)
    accounts.log.clear()

    grammar = course / "jp_grammar.json"
    grammar.write_text(grammar.read_text(encoding="utf-8").replace(
        "Made-up lesson", "Made-up lesson, published again"), encoding="utf-8")
    result = upload(course, "alice", accounts, now=NOW)

    assert accounts.log == [("put", "users/alice/course/jp_grammar.json"),
                            ("manifest", "alice")]
    assert result["unchanged"] == 3
    assert accounts.manifests["alice"]["files"]["jp_grammar.json"] == sha256(grammar.read_bytes())


def test_each_account_gets_its_own_folder(course):
    accounts = FakeAccounts()
    upload(course, "alice", accounts, now=NOW)
    upload(course, "bob", accounts, now=NOW)
    assert {p.split("/")[1] for p in accounts.files} == {"alice", "bob"}
    assert set(accounts.manifests) == {"alice", "bob"}


def test_a_folder_without_a_course_file_is_refused(course):
    (course / "jp_grammar.json").unlink()
    accounts = FakeAccounts()
    with pytest.raises(CourseRefused, match="jp_grammar.json"):
        upload(course, "alice", accounts, now=NOW)
    assert accounts.log == []


def test_a_word_whose_picture_is_missing_is_refused(course):
    (course / "img" / "L02_01.webp").unlink()
    accounts = FakeAccounts()
    with pytest.raises(CourseRefused, match="L02_01.webp"):
        upload(course, "alice", accounts, now=NOW)
    assert accounts.log == []


@pytest.mark.parametrize("uid", ["", "alice/../bob"])
def test_a_bad_uid_is_refused(course, uid):
    with pytest.raises(CourseRefused):
        upload(course, uid, FakeAccounts(), now=NOW)


def test_course_paths_and_manifest_name_the_same_files(course):
    paths = course_paths(course)
    manifest = build_manifest(paths)
    assert set(manifest["files"]) | {f"img/{p}" for p in manifest["pictures"]} == set(paths)


def test_the_manifest_keys_are_the_ones_the_app_reads(course):
    # build_manifest writes the keys and CourseManifest.fromJson reads them by name. A
    # rename on one side alone would load a manifest with no hashes on the phone.
    keys = set(build_manifest(course_paths(course)))
    assert keys == {"files", "pictures"}
    reader = (JP.parents[1] / "lib" / "quiet_room" / "course_source.dart").read_text(
        encoding="utf-8")
    for key in keys:
        assert f"json['{key}']" in reader, key


def test_publish_writes_the_course_folder_never_the_repo(monkeypatch):
    # The default course folder is outside the repo, and publish reads and writes there.
    repo = JP.parents[1]
    assert publish.LESSONS.parent == publish.ASSET.parent
    assert course_upload.COURSE_DIR == publish.ASSET.parent
    # conftest.py sets JP_COURSE_DIR, so read common.py's own default with it unset.
    import importlib

    import common
    try:
        monkeypatch.delenv("JP_COURSE_DIR")
        importlib.reload(common)
        assert repo not in common.COURSE_DIR.resolve().parents
        assert common.COURSE_DIR == Path.home() / "habitcrafts-course"
    finally:
        monkeypatch.undo()
        importlib.reload(common)
    assert common.COURSE_DIR == course_upload.COURSE_DIR


def test_publish_word_speech_runs_on_the_made_up_course(course):
    publish.publish_word_speech(course / "jp_lessons.json")
    words = {w["id"]: w for l in json.loads(
        (course / "jp_lessons.json").read_text(encoding="utf-8"))["lessons"] for w in l["items"]}
    assert any("痛" in s for s in words["L02_01"].get("speech", []))


def test_publish_upload_flag_uploads_the_course_folder(monkeypatch, tmp_path):
    accounts = FakeAccounts()
    calls = []
    # The class words join the word file before its speech forms (Task 16).
    monkeypatch.setattr(publish, "publish_class_words", lambda: calls.append("class words"))
    monkeypatch.setattr(publish, "publish_word_speech", lambda: calls.append("words"))
    monkeypatch.setattr(publish, "run", lambda: calls.append("grammar"))
    monkeypatch.setattr(course_upload, "FirebaseCourseClient", lambda bucket: accounts)
    monkeypatch.setattr(publish, "COURSE_DIR", COURSE)
    assert publish.main(["--upload", "alice", "--bucket", "demo"]) == 0
    assert calls == ["class words", "words", "grammar"]
    assert accounts.log[-1] == ("manifest", "alice")

    accounts.log.clear()
    calls.clear()
    assert publish.main([]) == 0
    assert calls == ["class words", "words", "grammar"]
    assert accounts.log == [], "no upload without --upload"
