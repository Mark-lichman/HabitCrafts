"""Guard: the OPM stays in step with the code (plan 2026-10-24, PIN-12).

Four sources must agree on the set of pipeline stages:
- STAGE_IO in pipeline/extraction_schemas.py (the typed contract),
- the diagram generator docs/opm-lesson-extraction.gen.js and the .drawio it writes,
- the OPL sentences in docs/opm-lesson-extraction.md,
- the module registry pipeline/jp/stages.py (which code runs which stage).

Each process box in the generator names its STAGE_IO key through proc(), which writes
it into the cell style as opmStage=<key>. The test reads those keys back from the
committed .drawio, after proving the .drawio equals a fresh run of the generator.
"""

from __future__ import annotations

import html
import json
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest

JP = Path(__file__).resolve().parents[1]
REPO = JP.parents[1]
DOCS = REPO / "docs"
GEN = DOCS / "opm-lesson-extraction.gen.js"
DRAWIO = DOCS / "opm-lesson-extraction.drawio"
OPL = DOCS / "opm-lesson-extraction.md"

sys.path.insert(0, str(JP))
sys.path.insert(0, str(JP.parent))

import extraction_schemas as xs  # noqa: E402
import stages  # noqa: E402
from common import INPUT_DIR  # noqa: E402
from course_mode import REAL_INPUTS  # noqa: E402

# Process fill color in the generator -> STAGE_IO kind (see S.lm / S.lmZ / S.det / S.human).
FILL_KIND = {"#dae8fc": xs.LM, "#b8d4f5": xs.LM, "#f0f0f0": xs.DET, "#ffe6cc": xs.HUMAN}

# The stages this plan adds (docs/plans/2026-10-24-japanese-typing-kanji-speaking.md).
NEW_STAGES = {
    "KanjiDrafting": xs.LM,
    "KanjiValidating": xs.DET,
    "Judging": xs.LM,
    "AnswerChecking": xs.DET,
    "SpeechChecking": xs.DET,
}


def _style(style: str) -> dict[str, str]:
    return dict(p.split("=", 1) for p in style.split(";") if "=" in p)


def _processes(xml_text: str) -> list[tuple[str, str, str, str]]:
    """(page, cell id, opmStage or '', kind from fill) for every process ellipse."""
    out = []
    root = ET.fromstring(xml_text)
    for diagram in root.iter("diagram"):
        page = diagram.get("name", "")
        for cell in diagram.iter("mxCell"):
            style = cell.get("style") or ""
            if cell.get("vertex") != "1" or not style.startswith("ellipse;"):
                continue
            st = _style(style)
            out.append((page, cell.get("id"), st.get("opmStage", ""),
                        FILL_KIND.get(st.get("fillColor", ""), "?")))
    return out


def _opl_sentences(md: str) -> list[str]:
    """Every numbered sentence under an 'OPL sentences:' line, continuations joined."""
    sentences: list[str] = []
    inside = False
    for line in md.splitlines():
        if line.startswith("## "):
            inside = False
        elif line.strip() == "OPL sentences:":
            inside = True
        elif inside and re.match(r"\d+\. ", line):
            sentences.append(line)
        elif inside and sentences and line.startswith("   ") and line.strip():
            sentences[-1] += " " + line.strip()
    return sentences


@pytest.fixture(scope="module")
def drawio_text() -> str:
    return DRAWIO.read_text(encoding="utf-8").replace("\r\n", "\n")


@pytest.fixture(scope="module")
def procs(drawio_text) -> list[tuple[str, str, str, str]]:
    return _processes(drawio_text)


def test_drawio_is_a_fresh_run_of_the_generator(tmp_path, drawio_text):
    node = shutil.which("node")
    assert node, "node is required to check the diagram against its generator"
    out = tmp_path / "fresh.drawio"
    subprocess.run([node, str(GEN), str(out)], check=True, capture_output=True)
    fresh = out.read_text(encoding="utf-8").replace("\r\n", "\n")
    assert drawio_text == fresh, "run: node docs/opm-lesson-extraction.gen.js, then commit"


def test_plan_stages_are_in_stage_io():
    for stage, kind in NEW_STAGES.items():
        assert stage in xs.STAGE_IO, f"{stage} missing from STAGE_IO"
        assert xs.STAGE_IO[stage][0] == kind, f"{stage}: kind should be {kind}"


def _unnamed(procs: list[tuple[str, str, str, str]]) -> list[str]:
    """'page / cell id' of every process box that names no opmStage."""
    return [f"{page} / {cid}" for page, cid, stage, _ in procs if not stage]


def test_every_generator_process_names_a_stage_io_entry(procs):
    assert procs, "no process boxes found in the diagram"
    assert not _unnamed(procs), (
        f"process boxes with no opmStage (use proc() in the generator): {_unnamed(procs)}")
    for page, cid, stage, _ in procs:
        assert stage in xs.STAGE_IO, f"{page} / {cid}: {stage} is not a STAGE_IO stage"


def test_every_process_box_kind_matches_stage_io(procs):
    for page, cid, stage, kind in procs:
        assert kind == xs.STAGE_IO[stage][0], (
            f"{page} / {cid}: {stage} is drawn as {kind}, STAGE_IO says {xs.STAGE_IO[stage][0]}")


def test_every_stage_io_stage_has_a_process_box(procs):
    drawn = {stage for _, _, stage, _ in procs}
    missing = sorted(set(xs.STAGE_IO) - drawn)
    assert not missing, f"no process box in the generator for: {missing}"


def test_every_stage_has_an_opm_name():
    assert set(xs.OPM_NAMES) == set(xs.STAGE_IO)
    names = list(xs.OPM_NAMES.values())
    assert len(set(names)) == len(names), "two stages share one OPM name"


def test_every_stage_io_stage_has_an_opl_sentence():
    sentences = _opl_sentences(OPL.read_text(encoding="utf-8"))
    assert sentences, "no OPL sentences found"
    missing = [s for s, name in xs.OPM_NAMES.items()
               if not any(f"**{name}**" in sent for sent in sentences)]
    assert not missing, f"no OPL sentence names: {missing}"


def _modules_on_disk() -> set[str]:
    skip = {"tests", "fixtures", "out", "drafts", "__pycache__"}
    return {p.relative_to(JP).as_posix() for p in JP.rglob("*.py")
            if not skip & set(p.relative_to(JP).parts[:-1])}


def _input_module(module: str) -> bool:
    """True for a registered module that moves with the course inputs: review/ holds the
    judge files and the scripts that applied them, and it sits in the course input folder
    (JP_COURSE_INPUT_DIR), outside the repo (plan 2026-11-30, Task 28, D4)."""
    return module.startswith("review/")


def test_every_pipeline_module_is_registered_or_a_helper():
    on_disk = _modules_on_disk()
    assert "publish.py" in on_disk
    unregistered = sorted(on_disk - set(stages.STAGES) - set(stages.HELPERS))
    assert not unregistered, f"register these in pipeline/jp/stages.py: {unregistered}"


def test_registry_entries_exist_and_name_real_stages():
    on_disk = _modules_on_disk()
    assert not set(stages.STAGES) & set(stages.HELPERS), "a module is both stage and helper"
    for module, names in stages.STAGES.items():
        assert names, f"{module}: registers no stage"
        for s in names:
            assert s in xs.STAGE_IO, f"{module}: {s} is not a STAGE_IO stage"
        if _input_module(module) and module not in on_disk:
            # In the input folder: checked there when the tests run on a real one.
            if REAL_INPUTS:
                assert (INPUT_DIR / module).is_file(), f"{module}: no such file in {INPUT_DIR}"
            continue
        assert module in on_disk, f"{module}: no such file"
    for module in stages.HELPERS:
        assert module in on_disk, f"helper {module}: no such file"


def test_refresh_fixtures_is_a_helper_and_ruby_is_registered():
    assert "refresh_fixtures.py" in stages.HELPERS
    assert stages.STAGES.get("ruby.py") == ("KanjiValidating",)


def test_stage_graph_still_composes():
    xs._check()


def test_guard_catches_an_unregistered_process(procs):
    bad = ('<mxfile><diagram name="X"><mxGraphModel><root>'
           '<mxCell id="P" style="ellipse;fillColor=#f0f0f0;" vertex="1"/>'
           '</root></mxGraphModel></diagram></mxfile>')
    bad_procs = _processes(bad)
    assert bad_procs == [("X", "P", "", xs.DET)]
    assert _unnamed(bad_procs) == ["X / P"], "the guard must flag a box with no opmStage"
    assert _unnamed(procs) == [], "the committed diagram must pass the same guard"


# ───────────── plan 2026-11-06 (jp-tutor-loop), Task 10, PIN-8 ─────────────
# SD5 and SD6 draw the built tutor loop: the lesson link, the Discuss mark, the say cards
# scored by Azure and the modes. The lesson doc describes the same, and both point at the
# code for the numbers.

LESSON_DOC = DOCS / "japanese-lessons.md"
MASTERY_RULE = REPO / "lib/components/pages/quiet_room_mastery/mastery_rule.dart"

TUTOR_LOOP_STAGES = {
    "LessonReviewing": xs.HUMAN,
    "DiscussMarking": xs.HUMAN,
    "PronunciationScoring": xs.DET,
}


def _diagram(drawio_text: str, prefix: str) -> str:
    """The XML of the one diagram page whose name starts with [prefix]."""
    pages = re.findall(r'<diagram name="([^"]*)".*?</diagram>', drawio_text, flags=re.S)
    bodies = re.findall(r'<diagram name="[^"]*".*?</diagram>', drawio_text, flags=re.S)
    found = [b for n, b in zip(pages, bodies) if n.startswith(prefix)]
    assert len(found) == 1, f"expected one page named {prefix}..., got {pages}"
    return found[0]


def _cell_values(page_xml: str) -> list[str]:
    """The unescaped `value` (the drawn label) of every cell on one diagram page."""
    return [html.unescape(cell.get("value", ""))
            for cell in ET.fromstring(page_xml).iter("mxCell")]


def _opl_section(md: str, heading: str) -> str:
    """The text of the '## <heading>' section, up to the next '## '."""
    m = re.search(rf"^## {re.escape(heading)}\n(.*?)(?=^## )", md, flags=re.S | re.M)
    assert m, f"no '## {heading}' section"
    return m.group(1)


def _cell_value(page_xml: str, cell_id: str) -> str:
    """The unescaped `value` of the one cell with id [cell_id] on one diagram page."""
    found = [html.unescape(cell.get("value", ""))
             for cell in ET.fromstring(page_xml).iter("mxCell") if cell.get("id") == cell_id]
    assert len(found) == 1, f"expected one cell {cell_id}, found {len(found)}"
    return found[0]


_MODE_LINE = re.compile(r"^(typed|recognition|spoken): (.*)$")


def _mode_table(cell_value: str) -> dict[str, set[str]]:
    """{mode: templates} read from the mode lines of a drawn box, `typed: fill · cloze`.

    Every HTML tag ends a line, so `<br>` splits the lines and the bold title is its own
    line. A line that does not start with a mode name is prose and is skipped. A trailing
    parenthesis on a mode line is a note, not a template."""
    table: dict[str, set[str]] = {}
    for line in re.sub(r"<[^>]+>", "\n", cell_value).splitlines():
        m = _MODE_LINE.match(line.strip())
        if not m:
            continue
        assert m.group(1) not in table, f"two {m.group(1)} lines in one box"
        body = re.sub(r"\(.*\)", "", m.group(2))
        table[m.group(1)] = {t.strip() for t in body.split("·") if t.strip()}
    return table


def _template_modes() -> dict[str, str]:
    """`kTemplateModes` in mastery_rule.dart: template name to mode (plan 2026-11-06, D18)."""
    body = re.search(r"kTemplateModes = \{(.*?)\};", MASTERY_RULE.read_text(encoding="utf-8"),
                     flags=re.S)
    assert body, "kTemplateModes not found in mastery_rule.dart"
    pairs = dict(re.findall(r"'(\w+)': ProbeMode\.(\w+)", body.group(1)))
    assert pairs, "kTemplateModes holds no entry"
    return pairs


def _templates_by_mode() -> dict[str, set[str]]:
    """`kTemplateModes` grouped the other way: mode name to the templates in it."""
    grouped: dict[str, set[str]] = {}
    for template, mode in _template_modes().items():
        grouped.setdefault(mode, set()).add(template)
    return grouped


def test_opm_tutor_loop_stages_are_in_stage_io():
    for stage, kind in TUTOR_LOOP_STAGES.items():
        assert stage in xs.STAGE_IO, f"{stage} missing from STAGE_IO"
        assert xs.STAGE_IO[stage][0] == kind, f"{stage}: kind should be {kind}"


def test_opm_discuss_mark_moves_no_grade_and_no_schedule():
    # PIN-6: a Discuss mark is read by no stage that grades, schedules, plans or judges.
    for stage in ("Grading", "Scheduling", "Planning", "MasteryJudging"):
        assert xs.DiscussMark not in xs.STAGE_IO[stage][1], f"{stage} reads the Discuss mark"
    assert xs.STAGE_IO["DiscussMarking"][2] == (xs.DiscussMark,)


def test_opm_counting_speech_is_scored_by_azure():
    # PIN-2: Grading reads the Azure verdict; the session's answers carry a recording.
    assert xs.PronunciationVerdict in xs.STAGE_IO["Grading"][1]
    assert xs.SpokenAnswer in xs.STAGE_IO["Answering"][2]
    assert {r.value for r in xs.PronunciationResult} == {"correct", "close", "wrong",
                                                         "unverified"}
    assert "spoken_close" in xs.StudyAttempt.model_fields


def test_opm_study_attempt_schema_cites_no_retired_two_hinted_reset():
    # The mastery rule has no two-hinted reset (docs/opm-lesson-extraction.md). The field
    # descriptions go into the model JSON schema, so the schema must not teach the old rule.
    description = xs.StudyAttempt.model_fields["spoken_close"].description
    assert description.startswith("A hinted spoken close")
    assert "PIN-10" in description
    assert "two-hinted" not in json.dumps(xs.StudyAttempt.model_json_schema())


def test_opm_sd5_and_sd6_draw_nothing_planned(drawio_text):
    for prefix in ("SD5", "SD6"):
        page = _diagram(drawio_text, prefix)
        assert "PLANNED" not in page, f"{prefix} still draws a planned gap box"
        assert "strokeColor=#b85450" not in page, f"{prefix} still draws a red gap box"


def test_opm_sd5_and_sd6_opl_name_nothing_planned():
    md = OPL.read_text(encoding="utf-8")
    for heading in ("SD5 — Studying", "SD6 — Mastery Judging"):
        text = _opl_section(md, heading)
        assert not re.search(r"\bplanned\b", text, flags=re.I), f"{heading} still says planned"


SESSION_WIDGET = REPO / "lib/components/pages/quiet_room_mastery/session_widget.dart"


def test_opm_sd5_opl_states_the_rotate_exception():
    # `nextProbe` takes a `rotate` marker (plan 2026-11-06, ASK-5) that skips the D19 pick for
    # Practice now and a same-day re-ask. While the code has it, SD5's Answering sentence, the
    # one place the OPL reads D19 on its own, names the exception beside the pick. The oracle
    # is the Dart signature, not the doc.
    dart = SESSION_WIDGET.read_text(encoding="utf-8")
    assert re.search(r"nextProbe\([^)]*\{bool rotate", dart, flags=re.S), \
        "nextProbe has no rotate marker: retire this guard with it"
    sd5 = _opl_section(OPL.read_text(encoding="utf-8"), "SD5 — Studying")
    answering = next(s for s in re.split(r"\n(?=\d+\. )", sd5) if "**Answering**" in s)
    assert "D19" in answering and "ASK-5" in answering, \
        "SD5's Answering sentence reads D19 without the ASK-5 exception"


def test_opm_sd6_records_the_close_rule_and_the_mode_table(drawio_text):
    sd6 = _opl_section(OPL.read_text(encoding="utf-8"), "SD6 — Mastery Judging")
    assert "PIN-10" in sd6 and "D18" in sd6
    for template in _template_modes():
        assert f"`{template}`" in sd6, f"SD6's OPL does not name the template {template}"
    # The diagram half reads the M61 box as a table, one mode a line, and compares it to
    # kTemplateModes grouped by mode. A word search over every SD6 label would still find
    # `typed`, `card` and `spoken` in other boxes (the mode heads, ATT6, R6) after a template
    # left the M61 lists, and would not see a template under the wrong mode.
    drawn = _mode_table(_cell_value(_diagram(drawio_text, "SD6"), "M61"))
    assert drawn == _templates_by_mode(), "SD6's M61 box differs from kTemplateModes"


_M61_FIXTURE = ("<b>Type it, see it, say it</b><br><font>Mastered needs a clear in every mode."
                "<br>typed: fill · cloze<br>recognition: choose · card"
                "<br>spoken: spoken · sayCard (Azure only)</font>")


def test_opm_mode_table_sees_a_moved_or_dropped_template():
    table = _mode_table(_M61_FIXTURE)
    assert table == {"typed": {"fill", "cloze"}, "recognition": {"choose", "card"},
                     "spoken": {"spoken", "sayCard"}}
    # A template moved to another mode line.
    moved = (_M61_FIXTURE.replace("typed: fill · cloze", "typed: cloze")
             .replace("recognition: choose", "recognition: fill · choose"))
    assert _mode_table(moved)["typed"] == {"cloze"}
    assert _mode_table(moved)["recognition"] == {"fill", "choose", "card"}
    # Two templates swapped between lines keep every name and still differ.
    swapped = (_M61_FIXTURE.replace("typed: fill", "typed: choose")
               .replace("recognition: choose", "recognition: fill"))
    assert _mode_table(swapped) != table
    # A template dropped from a line, with the same word still in the prose above.
    dropped = _M61_FIXTURE.replace(" · card", "").replace("every mode.", "every card.")
    assert _mode_table(dropped)["recognition"] == {"choose"}
    # A whole mode line dropped.
    gone = _M61_FIXTURE.replace("<br>spoken: spoken · sayCard (Azure only)", "")
    assert "spoken" not in _mode_table(gone)


def test_opm_every_page_labels_name_their_plan(drawio_text):
    # Each plan numbers its own pins and decisions from 1 (see _bare_plan_labels), and the
    # drawing cites several plans, so every drawn label on every page carries its plan date.
    pages = re.findall(r'<diagram name="([^"]*)"', drawio_text)
    assert any(name.startswith("SD5") for name in pages)
    assert any(name.startswith("SD6") for name in pages)
    for name in pages:
        for value in _cell_values(_diagram(drawio_text, name)):
            assert _bare_plan_labels(value) == [], f"{name} draws a bare label in: {value}"


def test_opm_lesson_doc_describes_the_tutor_loop():
    doc = LESSON_DOC.read_text(encoding="utf-8")
    low = doc.lower()
    for phrase in ("discuss with mari", "review the lesson", "say card", "type it", "see it",
                   "say it", "lesson reviewed", "practice listens, not counted"):
        assert phrase in low, f"the lesson doc does not describe: {phrase}"
    # De-mirror: the numbers stay in the code and the data files.
    for pointer in ("mastery_rule.dart", "kTemplateModes", "kTransferProbes", "kMoveOnClearDays",
                    "particle_sentences.json", "discuss_list_widget.dart"):
        assert pointer in doc, f"the lesson doc does not point at {pointer}"
    # ASK-3: an unverified spoken check after the reveal is wrong, so no grade row says
    # unscored is never wrong without saying so.
    row = next(line for line in doc.splitlines() if line.startswith("| unscored |"))
    assert "never wrong" not in row, f"the grades table still says: {row}"
    for ask in ("ASK-1", "ASK-2", "ASK-3", "ASK-4", "ASK-5"):
        assert f"plan 2026-11-06, {ask})" in doc, f"the lesson doc does not cite {ask}"


def _bare_plan_labels(text: str) -> list[str]:
    """Every `PIN-n` or `Dn` label in [text] whose enclosing parenthesis names no plan date.

    Each plan numbers its own pins and decisions from 1, so a bare label is ambiguous; the
    doc writes `(plan 2026-11-06, PIN-2)`, and this returns the labels that do not. A label is
    enclosed only when no `)` closes the nearest `(` before it reaches the label."""
    bare = []
    for m in re.finditer(r"PIN-\d+|\bD\d+\b", text):
        start = text.rfind("(", 0, m.start())
        end = text.find(")", m.end())
        enclosed = start != -1 and end != -1 and ")" not in text[start:m.start()]
        group = text[start:end] if enclosed else ""
        if not re.search(r"plan \d{4}-\d{2}-\d{2}", group):
            bare.append(m.group())
    return bare


def test_opm_lesson_doc_labels_name_their_plan():
    doc = LESSON_DOC.read_text(encoding="utf-8")
    assert _bare_plan_labels(doc) == [], "a PIN or D label in the lesson doc names no plan"


def _one_line(text: str) -> str:
    """[text] with every whitespace run collapsed to one space, so a dated parenthesis that
    wraps across a line break still reads `plan 2026-11-06`."""
    return re.sub(r"\s+", " ", text)


def test_opm_opl_labels_name_their_plan():
    # The OPL md cites plan 2026-10-24 in its header and plan 2026-11-06 in SD5 and SD6, and
    # each plan numbers its own labels from 1, so the whole md is scanned, not SD5 and SD6 alone.
    md = OPL.read_text(encoding="utf-8")
    assert _bare_plan_labels(_one_line(md)) == [], "a PIN or D label in the OPL md names no plan"


def test_opm_opl_label_scan_reads_a_wrapped_date():
    # The collapse is load-bearing: the scan reads `plan ` then the date, and a hard wrap
    # between them would report a dated label as bare.
    wrapped = "no self-mark (plan\n    2026-11-06, D10), and"
    assert _bare_plan_labels(wrapped) == ["D10"]
    assert _bare_plan_labels(_one_line(wrapped)) == []
    assert _bare_plan_labels(_one_line("in step (PIN-12): every\n`STAGE_IO`")) == ["PIN-12"]


def test_opm_label_scan_catches_a_bare_label():
    # The scan must be able to fail: a label with no date in its parenthesis, a label in no
    # parenthesis, and a label whose only date sits in a different parenthesis are all caught.
    assert _bare_plan_labels("hinted (PIN-5): the host") == ["PIN-5"]
    assert _bare_plan_labels("Mode first D19 picks") == ["D19"]
    assert _bare_plan_labels("(plan 2026-11-06, ASK-1) then (D11)") == ["D11"]
    # A bare label between a closed dated parenthesis and a later open one: the span from the
    # nearest `(` to the nearest `)` would cross the closed one and borrow its date.
    assert _bare_plan_labels("(plan 2026-11-06, ASK-1) then D11 (see above)") == ["D11"]
    assert _bare_plan_labels("D11 (plan 2026-11-06, ASK-1)") == ["D11"]
    assert _bare_plan_labels("(see above) D11, then (plan 2026-11-06, ASK-1)") == ["D11"]
    assert _bare_plan_labels("no count (plan 2026-10-24, PIN-13) and (PIN-10, plan "
                             "2026-11-06, ASK-2) and SD5 and D-day") == []


PLAN_BUILDER = REPO / "lib/components/pages/quiet_room_mastery/plan_builder.dart"


def _plan_parts() -> list[str]:
    """The `PlanSection` values in plan_builder.dart, as the OPM names them.

    `newItems` is spelled `new` in the OPM, because `new` is a Dart keyword only."""
    body = re.search(r"enum PlanSection \{(.*?);", PLAN_BUILDER.read_text(encoding="utf-8"),
                     flags=re.S)
    assert body, "enum PlanSection not found in plan_builder.dart"
    names = [n.strip() for n in body.group(1).split(",") if n.strip()]
    assert names, "PlanSection holds no value"
    return ["new" if n == "newItems" else n for n in names]


def _dart_int(name: str) -> int:
    m = re.search(rf"const int {name} = (\d+);", PLAN_BUILDER.read_text(encoding="utf-8"))
    assert m, f"{name} not found in plan_builder.dart"
    return int(m.group(1))


def _dart_minutes(name: str) -> int:
    """A `const int <name> = <minutes> * 60;` budget in plan_builder.dart, in minutes."""
    m = re.search(rf"const int {name} = (\d+) \* 60;", PLAN_BUILDER.read_text(encoding="utf-8"))
    assert m, f"{name} not found in plan_builder.dart as minutes * 60"
    return int(m.group(1))


def test_opm_sd5_day_plan_states_are_the_daily_practice_parts(drawio_text):
    # The Day Plan state boxes on SD5 are the parts of daily practice, in order. The oracle
    # is the Dart enum, so a retired section (repair, due, keep-sharp) cannot stay drawn.
    page = _diagram(drawio_text, "SD5")
    drawn = [re.sub(r"<[^>]+>", "", html.unescape(cell.get("value", "")))
             for cell in ET.fromstring(page).iter("mxCell")
             if re.fullmatch(r"PL\d+", cell.get("id") or "")]
    assert drawn == _plan_parts(), f"SD5 draws Day Plan states {drawn}"


def test_opm_sd5_opl_names_the_daily_practice_parts_and_caps():
    sd5 = _opl_section(OPL.read_text(encoding="utf-8"), "SD5 — Studying")
    sentences = re.split(r"\n(?=\d+\. )", sd5)
    day_plan = next(s for s in sentences if re.match(r"\d+\. \*\*Day Plan\*\* can be", s))
    named = re.findall(r"\*\*([\w-]+)\*\*", day_plan.split("can be", 1)[1])
    assert named == _plan_parts(), f"SD5's Day Plan sentence names {named}"
    planning = _one_line(next(s for s in sentences if "**Planning**" in s))
    assert f"{_dart_int('kLessonSize')} items" in planning, "Planning names no lesson size"
    assert f"at most {_dart_int('kNewPerLesson')} new" in planning, \
        "Planning names no new-item cap"
    # The minute budget is live in plan_builder.dart, so the sentence must restate its values.
    budget = re.search(r"aims at (\d+) minutes and stops at (\d+)\b", planning)
    assert budget, "Planning names no minute budget"
    assert [int(n) for n in budget.groups()] == \
        [_dart_minutes("kTargetSeconds"), _dart_minutes("kCeilingSeconds")], \
        f"Planning names the minute budget {budget.groups()}"


# ───────────── plan 2026-11-30 (learning-mastery-build), Task 33 ─────────────
# SD5 and SD6 draw the Learning and Mastery rule of mastery_rule.dart: New, Learning, Waiting,
# Mastered, ticks per format, then surprise checks in windows. The old clears rule (four clears
# on four days, the Shaky state and its two-clears regain) is gone from all three files. The
# oracle for the numbers is the Dart source.

ATTEMPT = REPO / "lib/components/pages/quiet_room_mastery/attempt.dart"
RULE_STATES = ["new", "learning", "waiting", "mastered"]
_OLD_RULE = re.compile(r"clears on four days|two clears|clears: 0 to 4|of 4 clears|2 clears",
                       flags=re.I)


def _old_rule_terms(text: str) -> list[str]:
    """Every phrase of the old clears rule in [text]."""
    return _OLD_RULE.findall(text)


def _format_ticks() -> str:
    """`kFormatCreditsNeeded` in attempt.dart, in `AttemptFormat` order: `pick 1, hear 3, ...`."""
    src = ATTEMPT.read_text(encoding="utf-8")
    order = re.search(r"enum AttemptFormat \{(.*?)\}", src, flags=re.S)
    body = re.search(r"kFormatCreditsNeeded = \{(.*?)\};", src, flags=re.S)
    assert order and body, "AttemptFormat or kFormatCreditsNeeded not found in attempt.dart"
    need = dict(re.findall(r"AttemptFormat\.(\w+): (\d+)", body.group(1)))
    formats = [f.strip() for f in order.group(1).split(",") if f.strip()]
    assert formats and set(formats) == set(need), "kFormatCreditsNeeded misses a format"
    return ", ".join(f"{f} {need[f]}" for f in formats)


def _check_windows() -> list[tuple[int, int]]:
    """`kCheckWindows` in mastery_rule.dart: (first day, last day) of each check window."""
    body = re.search(r"kCheckWindows = \[(.*?)\];", MASTERY_RULE.read_text(encoding="utf-8"),
                     flags=re.S)
    assert body, "kCheckWindows not found in mastery_rule.dart"
    windows = [(int(a), int(b)) for a, b in
               re.findall(r"\(min: (\d+), max: (\d+)\)", body.group(1))]
    assert windows, "kCheckWindows holds no window"
    return windows


def _checks_to_master() -> int:
    m = re.search(r"const int kChecksToMaster = (\d+);", MASTERY_RULE.read_text(encoding="utf-8"))
    assert m, "kChecksToMaster not found in mastery_rule.dart"
    return int(m.group(1))


def _states_the_rule(text: str) -> list[str]:
    """What [text] fails to state of the Dart rule: the ticks per format, the number of checks,
    and each check window in order. An empty list means it states all of them."""
    flat = _one_line(text)
    missing = []
    if _format_ticks() not in flat:
        missing.append(f"ticks {_format_ticks()}")
    if not re.search(rf"\b{_checks_to_master()} (?:right )?surprise checks?\b", flat):
        missing.append(f"{_checks_to_master()} surprise checks")
    at = 0
    for lo, hi in _check_windows():
        at = flat.find(f"{lo} to {hi}", at)
        if at == -1:
            missing.append(f"window {lo} to {hi}")
            break
    return missing


def _state_titles(page_xml: str, ids: list[str]) -> list[str]:
    """The bold title of each cell in [ids] on one diagram page, in [ids] order."""
    titles = []
    for cid in ids:
        m = re.search(r"<b>(.*?)</b>", _cell_value(page_xml, cid))
        titles.append(m.group(1) if m else "")
    return titles


def test_opm_draws_the_learning_and_mastery_states(drawio_text):
    sd6 = _diagram(drawio_text, "SD6")
    assert _state_titles(sd6, ["N6", "L6", "W6", "M6"]) == RULE_STATES
    assert "shaky" not in " ".join(_cell_values(sd6)).lower(), "SD6 still draws Shaky"
    sd5 = _diagram(drawio_text, "SD5")
    assert _state_titles(sd5, ["MS1", "MS2", "MS3", "MS4"]) == RULE_STATES
    assert "shaky" not in " ".join(_cell_values(sd5)).lower(), "SD5 still draws Shaky"


def test_opm_sd6_states_the_rule_numbers_from_the_dart_source(drawio_text):
    sd6_opl = _opl_section(OPL.read_text(encoding="utf-8"), "SD6 — Mastery Judging")
    assert _states_the_rule(sd6_opl) == [], "SD6's OPL differs from mastery_rule.dart"
    r6 = re.sub(r"<[^>]+>", " ", _cell_value(_diagram(drawio_text, "SD6"), "R6"))
    assert _states_the_rule(r6) == [], "SD6's R6 box differs from mastery_rule.dart"


def test_opm_holds_no_old_clears_rule():
    for path in (OPL, GEN, DRAWIO):
        found = _old_rule_terms(path.read_text(encoding="utf-8"))
        assert found == [], f"{path.name} still states the old clears rule: {found}"


# ───────────── plan 2026-12-19 (navigation-and-journeys), Task 12 ─────────────
# The Shaky status is deleted from mastery_rule.dart. SD6's OPL sentence 2 names the statuses
# and says how a cached status this build does not know reads. The oracle for both is the Dart
# enum `MasteryStatus` and the `orElse` arm of `MasteryStatus.fromName`.


def _dart_statuses() -> list[str]:
    """The values of `MasteryStatus` in mastery_rule.dart, as the docs name them (`neu` is
    `new`)."""
    body = re.search(r"enum MasteryStatus \{(.*?);", MASTERY_RULE.read_text(encoding="utf-8"),
                     flags=re.S)
    assert body, "enum MasteryStatus not found in mastery_rule.dart"
    code = re.sub(r"//[^\n]*", "", body.group(1))
    names = [n.strip() for n in code.split(",") if n.strip()]
    assert names, "enum MasteryStatus holds no value"
    return ["new" if n == "neu" else n for n in names]


def _dart_unknown_status() -> str:
    """The status `MasteryStatus.fromName` gives a name it does not know."""
    m = re.search(r"static MasteryStatus fromName\(.*?orElse: \(\) => MasteryStatus\.(\w+)\)",
                  MASTERY_RULE.read_text(encoding="utf-8"), flags=re.S)
    assert m, "MasteryStatus.fromName has no orElse arm in mastery_rule.dart"
    return "new" if m.group(1) == "neu" else m.group(1)


def _status_misses(sd6_opl: str) -> list[str]:
    """What SD6's OPL sentence 2 states wrongly about the Dart statuses. An empty list means
    it names each status, names no other, and states the unknown-status reading."""
    m = re.search(r"^2\. (.*?)(?=^3\. )", sd6_opl, flags=re.S | re.M)
    if not m:
        return ["no OPL sentence 2"]
    sentence = _one_line(m.group(1))
    statuses = _dart_statuses()
    named = re.findall(r"\*\*([a-z]+)\*\*", sentence)
    misses = [f"omits {s}" for s in statuses if s not in named]
    misses += [f"names {n}, not a MasteryStatus" for n in named if n not in statuses]
    reading = f"does not know reads as **{_dart_unknown_status()}** (`MasteryStatus.fromName`)"
    if reading not in sentence:
        misses.append(f"omits '{reading}'")
    return misses


def test_opm_sd6_names_the_dart_statuses_and_the_unknown_status_reading():
    sd6_opl = _opl_section(OPL.read_text(encoding="utf-8"), "SD6 — Mastery Judging")
    assert _status_misses(sd6_opl) == [], "SD6's OPL sentence 2 differs from mastery_rule.dart"
    assert _dart_statuses() == RULE_STATES
    for path in (OPL, GEN, DRAWIO):
        assert "shaky" not in path.read_text(encoding="utf-8").lower(), \
            f"{path.name} still names Shaky"


def test_opm_status_guard_can_fail():
    known = ", ".join(f"**{s}**" for s in _dart_statuses())
    reading = (f"A cached status this build does not know reads as "
               f"**{_dart_unknown_status()}** (`MasteryStatus.fromName`).")
    good = f"2. **Mastery State** can be {known}. {reading}\n3. next\n"
    assert _status_misses(good) == []
    # The sentence the Shaky deletion left behind: a status the enum lacks, and a wrong reading.
    old = ("2. **Mastery State** can be **new**, **learning**, **waiting**, or **mastered**. A "
           "cached state\n   from the old rule may still read **shaky**; the fold treats it as "
           "**mastered** and never makes\n   it.\n3. next\n")
    assert "names shaky, not a MasteryStatus" in _status_misses(old)
    assert any(miss.startswith("omits '") for miss in _status_misses(old))
    # A dropped status, a wrong reading, and a missing sentence 2 are each caught.
    assert _status_misses(good.replace("**waiting**, ", "")) == ["omits waiting"]
    wrong = "new" if _dart_unknown_status() != "new" else "mastered"
    assert _status_misses(good.replace(f"reads as **{_dart_unknown_status()}**",
                                       f"reads as **{wrong}**")) != []
    assert _status_misses("3. next\n") == ["no OPL sentence 2"]


def test_opm_schema_mirror_statuses_are_dart_statuses():
    # extraction_schemas.py mirrors MasteryStatus. Each value it accepts must be a status the
    # Dart enum holds, so a deleted status (Shaky) cannot stay in the mirror. A status the
    # mirror lacks is a separate, carried drift, so this checks only the one direction.
    extra = [m.value for m in xs.MasteryStatus if m.value not in _dart_statuses()]
    assert extra == [], f"MasteryStatus mirror holds statuses mastery_rule.dart lacks: {extra}"


def test_opm_rule_guards_can_fail():
    old = ("**Mastery State** changes from **learning** to **mastered** on the fourth counting "
           "clear: four clears on four days while due, and back to **mastered** after two clears.")
    assert _old_rule_terms(old) == ["clears on four days", "two clears"]
    assert _old_rule_terms("clears: 0 to 4 · n of 4 clears · 2 clears, the 2nd") != []
    assert _states_the_rule(old) != []
    # Windows out of order, or a changed tick count, are caught.
    lo_hi = [f"{lo} to {hi}" for lo, hi in _check_windows()]
    good = f"ticks: {_format_ticks()}. {_checks_to_master()} surprise checks: " + ", ".join(lo_hi)
    assert _states_the_rule(good) == []
    assert _states_the_rule(f"ticks: {_format_ticks()}. {_checks_to_master()} surprise checks: "
                            + ", ".join(reversed(lo_hi))) != []
    assert _states_the_rule(good.replace(_format_ticks(), "pick 1, hear 3")) != []
    # A dropped or changed check count is caught, though the ticks line, written as the doc
    # writes it ("write 3 (kFormatCreditsNeeded)"), holds the same digit and a space.
    n = _checks_to_master()
    doc_like = good.replace(f"{_format_ticks()}.", f"{_format_ticks()} (kFormatCreditsNeeded).")
    assert _states_the_rule(doc_like) == []
    assert _states_the_rule(doc_like.replace(f"{n} surprise checks", "surprise checks")) != []
    assert _states_the_rule(
        doc_like.replace(f"{n} surprise checks", f"{n + 2} surprise checks")) != []
    assert _states_the_rule(
        doc_like.replace(f"{n} surprise checks", f"{n} right surprise checks")) == []


def test_opm_schema_mirror_names_the_daily_practice_parts_and_caps():
    # extraction_schemas.py is the typed mirror of the OPM objects. Its Day Plan must name the
    # parts the Dart enum holds, in order, and the caps plan_builder.dart sets. The oracle is
    # the Dart source, so a retired section cannot stay. plan_builder.dart still holds the minute
    # budget (kTargetSeconds, kCeilingSeconds), so a minute figure must be one of those values.
    assert [m.value for m in xs.PlanSection] == _plan_parts(), \
        f"PlanSection mirrors {[m.value for m in xs.PlanSection]}"
    doc = _one_line(xs.DayPlan.__doc__ or "")
    assert f"{_dart_int('kLessonSize')} items" in doc, "DayPlan names no lesson size"
    assert f"at most {_dart_int('kNewPerLesson')} new" in doc, "DayPlan names no new-item cap"
    parts = _plan_parts()
    assert f"parts {', '.join(parts[:-1])} and {parts[-1]}" in doc, \
        "DayPlan names parts the Dart enum does not hold"
    minutes = {int(n) for n in re.findall(r"(\d+)[- ]minute", doc)}
    assert minutes <= {_dart_minutes("kTargetSeconds"), _dart_minutes("kCeilingSeconds")}, \
        f"DayPlan names a minute figure plan_builder.dart does not hold: {sorted(minutes)}"


def test_opm_grading_names_the_word_tap_as_a_hinted_source(drawio_text):
    # A tap on a word in a card's sentence marks the card hinted, like a grammar hint or a
    # lesson review (docs/japanese-lessons.md,
    # lib/components/pages/quiet_room_mastery/attempt.dart). The OPL and the Grading box
    # must name the grammar hint, the word tap and the lesson review.
    opl = " ".join(OPL.read_text(encoding="utf-8").split())
    assert ("A grammar hint, a word tap or a lesson review before the answer makes a right "
            "answer **hinted**") in opl, "the Grading OPL omits the word tap"
    assert "grammar hint, word tap or lesson review: hinted" in GEN.read_text(encoding="utf-8"), \
        "the generator's Grading box omits the word tap"
    assert "grammar hint, word tap or lesson review: hinted" in drawio_text, \
        "the drawn Grading box omits the word tap"


# ───────────── plan 2026-12-16 (lessons-and-learning-tree), Task 1 ─────────────
# The sheet extraction OPM has no STAGE_IO, so its text is bound to its generator directly:
# the .drawio is a fresh run of the generator, each OPD page has its OPL section, every bold
# name in a section is drawn on its page, every drawn process is named in its section, and the
# open questions table matches the drawn Open boxes. The plan's rulings D5, D8 and D12 are
# stated in both the text and the drawing, each with its plan date.

SHEET_GEN = DOCS / "opm-sheet-extraction.gen.js"
SHEET_DRAWIO = DOCS / "opm-sheet-extraction.drawio"
SHEET_OPL = DOCS / "opm-sheet-extraction.md"

# Each ruling of plan 2026-12-16 and the words its text and its drawn box must carry.
SHEET_RULINGS = {
    "D5": ("lesson pill", "ticks", "skill pill"),
    "D8": ("picture", "word large", "english choices"),
    "D12": ("tree panel", "tree button", "phone"),
}


@pytest.fixture(scope="module")
def sheet_drawio_text() -> str:
    return SHEET_DRAWIO.read_text(encoding="utf-8").replace("\r\n", "\n")


def _sheet_pages(drawio_text: str) -> dict[str, str]:
    """{OPD key: page XML}, the key being the first word of the page name (`SD`, `SD4`)."""
    pages = re.findall(r'<diagram name="([^"]*)".*?</diagram>', drawio_text, flags=re.S)
    bodies = re.findall(r'<diagram name="[^"]*".*?</diagram>', drawio_text, flags=re.S)
    keyed = {name.split()[0]: body for name, body in zip(pages, bodies)}
    assert len(keyed) == len(pages), f"two pages share one OPD key: {pages}"
    return keyed


def _sheet_sections(md: str) -> dict[str, str]:
    """{OPD key: section text} for every `## SDn — ...` heading of the OPL md."""
    found = re.findall(r"^## (SD\d*) — .*?\n(.*?)(?=^## |\Z)", md, flags=re.S | re.M)
    return {key: text for key, text in found}


def _titles(page_xml: str, processes_only: bool = False) -> set[str]:
    """The bold title of every vertex on one page, or of every process ellipse only."""
    titles = set()
    for cell in ET.fromstring(page_xml).iter("mxCell"):
        style = cell.get("style") or ""
        if cell.get("vertex") != "1" or (processes_only and not style.startswith("ellipse;")):
            continue
        m = re.match(r"<b>(.*?)</b>", html.unescape(cell.get("value", "")))
        if m:
            titles.add(html.unescape(m.group(1)))
    return titles


def _bold_names(section: str) -> set[str]:
    return set(re.findall(r"\*\*(.+?)\*\*", _one_line(section)))


def _section_page_mismatch(section: str, page_xml: str) -> list[str]:
    """What one OPL section and its drawn page disagree on: a bold name in the text that the
    page does not draw, or a drawn process the text does not name in bold."""
    drawn = _titles(page_xml)
    named = _bold_names(section)
    out = [f"not drawn: {n}" for n in sorted(named - drawn)]
    out += [f"not in the text: {p}" for p in sorted(_titles(page_xml, True) - named)]
    return out


def _open_questions(md: str) -> dict[str, str]:
    """{question: OPD key} from the `## Open questions` table."""
    return dict(re.findall(r"^\| (Q\d+) \| (SD\d*) \|", md, flags=re.M))


def _drawn_questions(page_xml: str) -> set[str]:
    return {q for v in _cell_values(page_xml) for q in re.findall(r"\b(Q\d+):", v)}


def _ruling_blocks(text: str, ruling: str) -> list[str]:
    """Every bullet or paragraph of [text] that cites [ruling] of plan 2026-12-16."""
    blocks = re.split(r"\n(?=- |\n)", text)
    return [_one_line(b).lower() for b in blocks
            if f"plan 2026-12-16, {ruling})" in _one_line(b)]


def test_sheet_drawio_is_a_fresh_run_of_its_generator(tmp_path, sheet_drawio_text):
    node = shutil.which("node")
    assert node, "node is required to check the diagram against its generator"
    out = tmp_path / "fresh.drawio"
    subprocess.run([node, str(SHEET_GEN), str(out)], check=True, capture_output=True)
    fresh = out.read_text(encoding="utf-8").replace("\r\n", "\n")
    assert sheet_drawio_text == fresh, "run: node docs/opm-sheet-extraction.gen.js, then commit"


def test_sheet_opm_has_one_section_per_drawn_page(sheet_drawio_text):
    pages = _sheet_pages(sheet_drawio_text)
    sections = _sheet_sections(SHEET_OPL.read_text(encoding="utf-8"))
    assert set(pages) == set(sections), f"pages {sorted(pages)}, sections {sorted(sections)}"
    assert {"SD4", "SD5", "SD6"} <= set(pages)


def test_sheet_opm_text_and_drawing_name_the_same_things(sheet_drawio_text):
    pages = _sheet_pages(sheet_drawio_text)
    sections = _sheet_sections(SHEET_OPL.read_text(encoding="utf-8"))
    for key, section in sections.items():
        assert _section_page_mismatch(section, pages[key]) == [], f"{key} text and drawing differ"


def test_sheet_opm_open_questions_match_the_drawn_open_boxes(sheet_drawio_text):
    pages = _sheet_pages(sheet_drawio_text)
    table = _open_questions(SHEET_OPL.read_text(encoding="utf-8"))
    assert {f"Q{n}" for n in range(13, 20)} <= set(table), "Q13 to Q19 missing from the table"
    for key, page_xml in pages.items():
        wanted = {q for q, opd in table.items() if opd == key}
        assert _drawn_questions(page_xml) == wanted, f"{key} draws other open questions"


def test_sheet_opm_states_the_plan_rulings(sheet_drawio_text):
    md = SHEET_OPL.read_text(encoding="utf-8")
    values = [_one_line(re.sub(r"<[^>]+>", " ", v)).lower()
              for page in _sheet_pages(sheet_drawio_text).values() for v in _cell_values(page)]
    for ruling, words in SHEET_RULINGS.items():
        text = _ruling_blocks(md, ruling)
        assert text, f"the OPL md does not cite (plan 2026-12-16, {ruling})"
        drawn = [v for v in values if f"plan 2026-12-16, {ruling.lower()})" in v]
        assert drawn, f"no drawn box cites (plan 2026-12-16, {ruling})"
        for word in words:
            assert any(word in b for b in text), f"the md's {ruling} text omits {word}"
            assert any(word in v for v in drawn), f"the drawn {ruling} box omits {word}"


def test_sheet_opm_planning_node_states_rule_10(sheet_drawio_text):
    """The SD Planning node states rule 10 (operator ruling 2026-12-17): a brand-new learner
    gets no New until a first lesson answer, and the home lesson card is the way in."""
    planning = [v for v in _cell_values(_sheet_pages(sheet_drawio_text)["SD"])
                if v.startswith("<b>Planning</b>")]
    assert len(planning) == 1, "SD draws one Planning node"
    label = planning[0].lower()
    assert "any items" not in label, "the Planning node keeps the retired any-items claim"
    assert "no new until a first lesson answer" in label
    assert "home lesson card" in label


def test_sheet_opm_labels_name_their_plan(sheet_drawio_text):
    md = SHEET_OPL.read_text(encoding="utf-8")
    assert _bare_plan_labels(_one_line(md)) == [], "a PIN or D label in the sheet OPM names no plan"
    for key, page_xml in _sheet_pages(sheet_drawio_text).items():
        for value in _cell_values(page_xml):
            assert _bare_plan_labels(value) == [], f"{key} draws a bare label in: {value}"


def test_sheet_opm_binding_guards_can_fail():
    page = ('<diagram name="SD9 x"><mxGraphModel><root>'
            '<mxCell id="P" style="ellipse;fillColor=#f0f0f0;" vertex="1" '
            'value="&lt;b&gt;Tick Judging&lt;/b&gt;"/>'
            '<mxCell id="O" style="rounded=0;" vertex="1" value="&lt;b&gt;Study Record&lt;/b&gt;"/>'
            '<mxCell id="Q" style="text;" vertex="1" value="&lt;b&gt;Open&lt;/b&gt;&lt;br&gt;Q4: x"/>'
            '</root></mxGraphModel></diagram>')
    good = "- **Tick Judging** affects **Study Record**."
    assert _section_page_mismatch(good, page) == []
    # A name the text adds and the page does not draw.
    assert _section_page_mismatch(good + " It requires **Lesson Run**.", page) == \
        ["not drawn: Lesson Run"]
    # A drawn process the text no longer names.
    assert _section_page_mismatch("- **Study Record** holds ticks.", page) == \
        ["not in the text: Tick Judging"]
    assert _drawn_questions(page) == {"Q4"}
    assert _open_questions("| Q4 | SD9 | Why? |\n| Q5 | SD | How? |") == {"Q4": "SD9", "Q5": "SD"}
    assert _sheet_pages(f"<mxfile>{page}</mxfile>").keys() == {"SD9"}
    md = "## SD9 — X\n\n- a lesson pill (plan 2026-12-16, D5).\n\n## Open questions\n"
    assert _sheet_sections(md).keys() == {"SD9"}
    assert _ruling_blocks(md, "D5") == ["- a lesson pill (plan 2026-12-16, d5)."]
    assert _ruling_blocks(md, "D8") == []


# ───────────── plan 2026-12-16 (sheet-upload-and-extraction), Task 5 ─────────────
# SD5's Sheet Link names where the goal links are stored. The app stores them on the sheet's
# material document (plan 2026-12-16 sheet-upload-and-extraction, D4), so the OPL sentence and
# the drawn box must name the collection and the field the Dart source writes.

GOAL_LINKING = REPO / "lib/quiet_room/sheets/goal_linking_widget.dart"
MATERIALS = REPO / "lib/quiet_room/materials.dart"


def _goal_link_collection() -> str:
    """The collection under `users/{uid}` that SheetGoalLinks writes the goal links to."""
    found = set(re.findall(r"firestore\.collection\('users/\$uid/(\w+)'\)",
                           GOAL_LINKING.read_text(encoding="utf-8")))
    assert len(found) == 1, f"expected one goal link collection, found {sorted(found)}"
    return found.pop()


def _goal_ids_field() -> str:
    """The value of kGoalIdsField, the material field that holds the linked goal ids."""
    m = re.search(r"const String kGoalIdsField = '(\w+)';",
                  MATERIALS.read_text(encoding="utf-8"))
    assert m, "materials.dart declares no kGoalIdsField"
    return m.group(1)


def _sheet_link_sentence(section: str) -> str:
    """The one bullet of the SD5 section that says what yields Sheet Link."""
    found = [_one_line(b) for b in re.split(r"\n(?=- )", section)
             if "yields **Sheet Link**" in _one_line(b)]
    assert len(found) == 1, f"expected one bullet that yields Sheet Link, found {len(found)}"
    return found[0]


def _sheet_link_misses(text: str, collection: str, field: str) -> list[str]:
    """What [text], a statement of Sheet Link, gets wrong about where the links are stored."""
    paths = re.findall(r"users/\{uid\}/[\w/{}]+", text)
    want = f"users/{{uid}}/{collection}/{{id}}"
    out = [f"names {p}, not {want}" for p in paths if p != want]
    if want not in paths:
        out.append(f"does not name {want}")
    if not re.search(rf"\b{re.escape(field)}\b", text):
        out.append(f"does not name the field {field}")
    return out


def test_sheet_opm_sheet_link_names_the_stored_path(sheet_drawio_text):
    collection, field = _goal_link_collection(), _goal_ids_field()
    md = SHEET_OPL.read_text(encoding="utf-8")
    sentence = _sheet_link_sentence(_sheet_sections(md)["SD5"])
    assert _sheet_link_misses(sentence, collection, field) == [], sentence
    drawn = _cell_value(_sheet_pages(sheet_drawio_text)["SD5"], "SGL")
    assert _sheet_link_misses(drawn, collection, field) == [], drawn


def test_sheet_link_guard_can_fail():
    good = "yields **Sheet Link** (`users/{uid}/jp_materials/{id}`, field `goalIds`)."
    assert _sheet_link_misses(good, "jp_materials", "goalIds") == []
    # A path the code never writes.
    assert _sheet_link_misses(
        "yields **Sheet Link** (`users/{uid}/jp_sheets/{sheetId}`, field `goalIds`).",
        "jp_materials", "goalIds") == [
            "names users/{uid}/jp_sheets/{sheetId}, not users/{uid}/jp_materials/{id}",
            "does not name users/{uid}/jp_materials/{id}"]
    # The right path with no field.
    assert _sheet_link_misses("**Sheet Link** (`users/{uid}/jp_materials/{id}`).",
                              "jp_materials", "goalIds") == ["does not name the field goalIds"]
    # No path at all.
    assert _sheet_link_misses("yields **Sheet Link**, field goalIds.",
                              "jp_materials", "goalIds") == \
        ["does not name users/{uid}/jp_materials/{id}"]
    assert _sheet_link_sentence("- a\n- It yields **Sheet Link**\n  (here).\n- b") == \
        "- It yields **Sheet Link** (here)."
