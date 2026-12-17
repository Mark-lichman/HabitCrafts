"""The course upload against a made-up course (plan 2026-11-30-learning-mastery-build,
Task 19, D4).

publish.py no longer writes the app's assets: it rewrites the course folder outside the
repo and uploads it to an account (course_upload.py). These cases run on the small
made-up course in tests/fixtures/course/, through a fake account that records each
Storage write and the Firestore manifest. They pin the account layout the app reads
(lib/quiet_room/course_source.dart): the files under users/<uid>/course/, pictures under
img/, the manifest last, a re-upload that sends only changed files, and the refusals.
The sample cases (plan 2026-12-11-onboarding, Task 8) pin the samples/jp/ layout the same
way, through a fake bucket.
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
        "users/alice/course/jp_lessons_lean.json",
    ]
    assert accounts.log[-1] == ("manifest", "alice")
    assert all(kind == "put" for kind, _ in accounts.log[:-1])
    for name in ("jp_lessons.json", "jp_grammar.json", "jp_lessons_lean.json"):
        assert accounts.files[f"users/alice/course/{name}"] == (course / name).read_bytes()
    assert accounts.types["users/alice/course/jp_lessons.json"].startswith("application/json")
    assert accounts.types["users/alice/course/img/L02_00.webp"] == "image/webp"
    assert result["unchanged"] == 0


def test_the_manifest_holds_a_hash_per_file_and_per_picture(course):
    accounts = FakeAccounts()
    upload(course, "alice", accounts, now=NOW)
    manifest = accounts.manifests["alice"]
    assert manifest["files"] == {
        n: sha256((course / n).read_bytes())
        for n in ("jp_lessons.json", "jp_grammar.json", "jp_lessons_lean.json")}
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
    # The words file, the lean file and the two pictures.
    assert result["unchanged"] == 4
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


# Samples (plan 2026-12-11-onboarding, Task 8, D7): a sample is a course folder that any
# signed-in learner may add. It goes to Storage samples/jp/<sampleId>/ with its own
# manifest file, and samples/jp/index.json lists every sample for the material step.


class FakeBucket:
    """The project's Storage, as the sample upload sees it."""

    def __init__(self):
        self.files: dict[str, bytes] = {}
        self.types: dict[str, str] = {}
        # Every write, in order.
        self.log: list[str] = []

    def get_file(self, path):
        return self.files.get(path)

    def put_file(self, path, data, content_type):
        self.files[path] = data
        self.types[path] = content_type
        self.log.append(path)

    def json(self, path):
        return json.loads(self.files[path])


def test_a_sample_goes_under_samples_with_its_manifest_then_the_index(course):
    bucket = FakeBucket()
    result = course_upload.upload_sample(course, "verb-pairs", "Verb pairs", bucket,
                                         now=NOW)

    assert sorted(bucket.files) == [
        "samples/jp/index.json",
        "samples/jp/verb-pairs/img/L02_00.webp",
        "samples/jp/verb-pairs/img/L02_01.webp",
        "samples/jp/verb-pairs/jp_grammar.json",
        "samples/jp/verb-pairs/jp_lessons.json",
        "samples/jp/verb-pairs/jp_lessons_lean.json",
        "samples/jp/verb-pairs/manifest.json",
    ]
    # The course files first, then the sample's manifest, then the index: a learner who
    # finds a sample in the index finds every file its manifest names.
    assert bucket.log[-2:] == ["samples/jp/verb-pairs/manifest.json", "samples/jp/index.json"]
    assert not any(p.startswith("users/") for p in bucket.files)
    for name in ("jp_lessons.json", "jp_grammar.json"):
        assert bucket.files[f"samples/jp/verb-pairs/{name}"] == (course / name).read_bytes()
    assert bucket.types["samples/jp/verb-pairs/manifest.json"].startswith("application/json")
    assert bucket.types["samples/jp/index.json"].startswith("application/json")
    assert result["unchanged"] == 0


def test_a_sample_manifest_has_the_course_manifest_shape(course):
    # The app reads a sample's manifest as it reads an account's: the same keys, so
    # CourseManifest.fromJson needs no second reader.
    bucket = FakeBucket()
    course_upload.upload_sample(course, "verb-pairs", "Verb pairs", bucket, now=NOW)
    manifest = bucket.json("samples/jp/verb-pairs/manifest.json")
    assert manifest == {**build_manifest(course_paths(course)), "publishedAt": NOW.isoformat()}


def test_the_index_lists_each_sample_id_title_and_sheet_count(course):
    bucket = FakeBucket()
    course_upload.upload_sample(course, "verb-pairs", "Verb pairs", bucket, now=NOW)
    course_upload.upload_sample(course, "adjectives", "Adjectives", bucket, sheets=2, now=NOW)
    index = bucket.json("samples/jp/index.json")
    assert index["samples"] == [
        {"id": "adjectives", "title": "Adjectives", "sheetCount": 2},
        {"id": "verb-pairs", "title": "Verb pairs", "sheetCount": 1},
    ]
    assert index["updatedAt"] == NOW.isoformat()


def test_a_second_sample_upload_replaces_its_index_row_and_sends_only_changes(course):
    bucket = FakeBucket()
    course_upload.upload_sample(course, "verb-pairs", "Verb pairs", bucket, now=NOW)
    bucket.log.clear()

    grammar = course / "jp_grammar.json"
    grammar.write_text(grammar.read_text(encoding="utf-8").replace(
        "Made-up lesson", "Made-up lesson, published again"), encoding="utf-8")
    result = course_upload.upload_sample(course, "verb-pairs", "Verb pairs, Mari", bucket,
                                         now=NOW)

    assert bucket.log == ["samples/jp/verb-pairs/jp_grammar.json",
                          "samples/jp/verb-pairs/manifest.json", "samples/jp/index.json"]
    assert result["unchanged"] == 4
    assert bucket.json("samples/jp/index.json")["samples"] == [
        {"id": "verb-pairs", "title": "Verb pairs, Mari", "sheetCount": 1}]


def test_a_broken_index_stops_the_sample_upload_before_any_write(course):
    # An index that is not JSON is refused before any write, so no sample is lost from it.
    bucket = FakeBucket()
    bucket.files["samples/jp/index.json"] = b"not json"
    with pytest.raises(CourseRefused, match="index.json"):
        course_upload.upload_sample(course, "verb-pairs", "Verb pairs", bucket, now=NOW)
    assert bucket.log == []


@pytest.mark.parametrize("samples", [None, ["x"], "x", {"id": "x"}, [{"id": "a"}, 3]])
def test_an_index_whose_samples_are_not_rows_stops_before_any_write(course, samples):
    # JSON that parses but holds no list of rows is refused before the course files go up.
    bucket = FakeBucket()
    bucket.files["samples/jp/index.json"] = json.dumps({"samples": samples}).encode("utf-8")
    with pytest.raises(CourseRefused, match="index.json"):
        course_upload.upload_sample(course, "verb-pairs", "Verb pairs", bucket, now=NOW)
    assert bucket.log == []


def test_an_index_without_a_samples_key_takes_the_first_row(course):
    bucket = FakeBucket()
    bucket.files["samples/jp/index.json"] = b'{"note": "kept"}'
    course_upload.upload_sample(course, "verb-pairs", "Verb pairs", bucket, now=NOW)
    index = bucket.json("samples/jp/index.json")
    assert index["note"] == "kept"
    assert index["samples"] == [{"id": "verb-pairs", "title": "Verb pairs", "sheetCount": 1}]


@pytest.mark.parametrize("sample_id", ["", "Verb", "a/b", "..", "a b", "-x", "x" * 65])
def test_a_bad_sample_id_is_refused(course, sample_id):
    # The id becomes a Storage folder and a path on the device, so only a plain slug passes.
    bucket = FakeBucket()
    with pytest.raises(CourseRefused):
        course_upload.upload_sample(course, sample_id, "Title", bucket, now=NOW)
    assert bucket.log == []


@pytest.mark.parametrize("title,sheets", [("", 1), ("  ", 1), ("Verb pairs", 0)])
def test_a_sample_without_a_title_or_a_sheet_is_refused(course, title, sheets):
    bucket = FakeBucket()
    with pytest.raises(CourseRefused):
        course_upload.upload_sample(course, "verb-pairs", title, bucket, sheets=sheets,
                                    now=NOW)
    assert bucket.log == []


def test_a_sample_folder_without_a_course_file_is_refused(course):
    (course / "jp_lessons.json").unlink()
    bucket = FakeBucket()
    with pytest.raises(CourseRefused, match="jp_lessons.json"):
        course_upload.upload_sample(course, "verb-pairs", "Verb pairs", bucket, now=NOW)
    assert bucket.log == []


def test_the_sample_flag_uploads_a_sample_not_an_account(monkeypatch, course):
    bucket = FakeBucket()
    monkeypatch.setattr(course_upload, "FirebaseSampleClient", lambda b: bucket)
    monkeypatch.setattr(course_upload, "FirebaseCourseClient",
                        lambda b: pytest.fail("no account upload with --sample"))
    assert course_upload.main(["--sample", "verb-pairs", "--title", "Verb pairs",
                               "--sheets", "3", "--course-dir", str(course),
                               "--bucket", "demo"]) == 0
    assert bucket.json("samples/jp/index.json")["samples"] == [
        {"id": "verb-pairs", "title": "Verb pairs", "sheetCount": 3}]


@pytest.mark.parametrize("argv", [
    # A sample names its own folder, so the account's course is never sent as a sample.
    ["--sample", "verb-pairs", "--title", "Verb pairs"],
    ["--sample", "verb-pairs", "--course-dir", "x"],
    ["alice", "--sample", "verb-pairs", "--title", "T", "--course-dir", "x"],
    [],
])
def test_the_command_line_refuses_a_mixed_or_half_sample(monkeypatch, argv):
    monkeypatch.setattr(course_upload, "FirebaseSampleClient", lambda b: pytest.fail("sent"))
    monkeypatch.setattr(course_upload, "FirebaseCourseClient", lambda b: pytest.fail("sent"))
    with pytest.raises(SystemExit) as exit_:
        course_upload.main(argv)
    assert exit_.value.code == 2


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
