// The design doc and the sheet extraction OPM after the subject ruling and the two trees (plan
// 2026-12-26-two-trees-and-design-gaps, Task 1.6, PIN-13, PIN-18, PIN-20, PIN-3).
//
// A sheet in another subject uploads, the job goes on, and the sheet waits for its subject: its
// tree shows "Not yet available for this subject" with a Request button. So no Sheet Job state is
// named not Japanese, and nothing stops the job. The Sheet Profile keeps its not Japanese state.
// SD4 Skill Mapping holds the two skill rules (fixed core skills on the Big tree, the AI sort at
// goal linking with the sheet skill), not the old topic step. The design doc names the Big tree
// and the Little tree, and holds no "Your tree".
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _designPath = 'docs/design/lessons-and-learning-tree.md';
const _opmPath = 'docs/opm-sheet-extraction.md';
const _genPath = 'docs/opm-sheet-extraction.gen.js';
const _drawioPath = 'docs/opm-sheet-extraction.drawio';
const _notYetAvailable = 'Not yet available for this subject';

String _read(String path) =>
    File(path).readAsStringSync().replaceAll('\r\n', '\n');

String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ');

/// One drawn box: its page, id, style name or style text, bounds and bold title.
class _Box {
  _Box(this.page, this.id, this.style, this.x, this.y, this.w, this.h,
      this.title);
  final String page;
  final String id;
  final String style;
  final double x, y, w, h;
  final String title;

  bool get isState =>
      style == 'state' || style.startsWith('rounded=1;arcSize=50;');

  bool inside(_Box o) =>
      page == o.page &&
      x >= o.x &&
      y >= o.y &&
      x + w <= o.x + o.w &&
      y + h <= o.y + o.h;
}

/// The boxes of a draw.io file, one page at a time.
List<_Box> _drawioBoxes(String xml) {
  final boxes = <_Box>[];
  final page = RegExp(r'<diagram name="([^"]*)".*?</diagram>', dotAll: true);
  final cell = RegExp(
      r'<mxCell id="([^"]+)" value="([^"]*)" style="([^"]*)" vertex="1"[^>]*>'
      r'<mxGeometry x="([\d.]+)" y="([\d.]+)" width="([\d.]+)" height="([\d.]+)"');
  for (final p in page.allMatches(xml)) {
    for (final c in cell.allMatches(p.group(0)!)) {
      final title =
          RegExp(r'&lt;b&gt;(.*?)&lt;/b&gt;').firstMatch(c.group(2)!)?.group(1);
      boxes.add(_Box(
          p.group(1)!,
          c.group(1)!,
          c.group(3)!,
          double.parse(c.group(4)!),
          double.parse(c.group(5)!),
          double.parse(c.group(6)!),
          double.parse(c.group(7)!),
          title ?? ''));
    }
  }
  return boxes;
}

/// The `node(...)` boxes of the generator, one page (the code before each `page(` call) at a
/// time.
List<_Box> _generatorBoxes(String js) {
  final boxes = <_Box>[];
  final node =
      RegExp(r"node\('(\w+)', S\.(\w+), (\d+), (\d+), (\d+), (\d+), '([^']*)'");
  final chunks = js.split(RegExp(r'const p\d+ = page\('));
  for (var i = 0; i < chunks.length; i++) {
    for (final m in node.allMatches(chunks[i])) {
      boxes.add(_Box(
          'page $i',
          m.group(1)!,
          m.group(2)!,
          double.parse(m.group(3)!),
          double.parse(m.group(4)!),
          double.parse(m.group(5)!),
          double.parse(m.group(6)!),
          m.group(7)!));
    }
  }
  return boxes;
}

/// The titles of the state boxes drawn inside a box titled [owner].
List<String> _statesOf(List<_Box> boxes, String owner) => [
      for (final o in boxes.where((b) => b.title == owner))
        for (final s in boxes.where((b) => b.isState && b.inside(o))) s.title
    ];

/// The `## SD4 — ...` section of the OPM doc, up to the next level 2 heading.
String _sd4(String md) {
  final start = md.indexOf('\n## SD4 ');
  expect(start, isNot(-1), reason: 'the OPM doc has no SD4 section');
  final end = md.indexOf('\n## ', start + 1);
  return md.substring(start, end == -1 ? md.length : end);
}

/// The design doc's `### Delete` section, from its heading line to the next level 2 heading.
String _deleteSection(String md) {
  final start = RegExp(r'^### Delete', multiLine: true).firstMatch(md)?.start;
  expect(start, isNotNull, reason: 'the design doc has no ### Delete section');
  final end = RegExp(r'^## ', multiLine: true).firstMatch(md.substring(start!));
  return md.substring(start, end == null ? md.length : start + end.start);
}

void main() {
  final design = _read(_designPath);
  final opm = _read(_opmPath);
  final gen = _read(_genPath);
  final drawio = _read(_drawioPath);

  group('a sheet in another subject waits for its subject (PIN-13)', () {
    test('the OPM doc no longer stops the job or moves the Sheet Job', () {
      expect(_oneLine(opm), isNot(contains('stops the job')));
      expect(_oneLine(opm), isNot(contains('to *not Japanese*')));
    });

    test('the generator and the drawio draw no stop edge and no JB3 state', () {
      for (final text in [gen, drawio]) {
        expect(text, isNot(contains('not Japanese: stop')));
      }
      expect(gen, isNot(contains("'JB3'")));
      expect(drawio, isNot(contains('id="JB3"')));
    });

    test('both docs name the not yet available line', () {
      expect(_oneLine(design), contains(_notYetAvailable));
      expect(_oneLine(opm), contains(_notYetAvailable));
      expect(_oneLine(design), contains('Request button'));
    });

    test('no Sheet Job state is named not Japanese', () {
      final drawn = _drawioBoxes(drawio);
      final generated = _generatorBoxes(gen);
      for (final boxes in [drawn, generated]) {
        // The Sheet Job draws its states on SD and SD1, and the Sheet Profile keeps its own.
        expect(_statesOf(boxes, 'Sheet Job'), contains('needs review'));
        expect(_statesOf(boxes, 'Sheet Job'), isNot(contains('not Japanese')));
        expect(_statesOf(boxes, 'Sheet Profile'), contains('not Japanese'));
      }
      final jobStates = RegExp(r'\*\*Sheet Job\*\* can be[^.]*\.')
          .allMatches(_oneLine(opm))
          .map((m) => m.group(0)!)
          .toList();
      expect(jobStates, isNotEmpty);
      for (final sentence in jobStates) {
        expect(sentence, isNot(contains('not Japanese')));
      }
      expect(
          _oneLine(opm),
          contains(
              '**Sheet Profile** can be *Japanese*, *not Japanese* or *unclear*'));
    });

    test('the state reader can fail', () {
      const xml = '<mxfile><diagram name="SD1 x"><mxGraphModel><root>'
          '<mxCell id="JOB" value="&lt;b&gt;Sheet Job&lt;/b&gt;" style="rounded=0;" '
          'vertex="1" parent="1"><mxGeometry x="100" y="100" width="300" height="100" '
          'as="geometry"/></mxCell>'
          '<mxCell id="S1" value="&lt;b&gt;not Japanese&lt;/b&gt;" '
          'style="rounded=1;arcSize=50;" vertex="1" parent="1"><mxGeometry x="110" '
          'y="150" width="100" height="30" as="geometry"/></mxCell>'
          '<mxCell id="S2" value="&lt;b&gt;added&lt;/b&gt;" style="rounded=1;arcSize=50;" '
          'vertex="1" parent="1"><mxGeometry x="500" y="150" width="100" height="30" '
          'as="geometry"/></mxCell>'
          '</root></mxGraphModel></diagram></mxfile>';
      expect(_statesOf(_drawioBoxes(xml), 'Sheet Job'), ['not Japanese']);
      const js = "node('JOB', S.objTop, 100, 100, 300, 100, 'Sheet Job', '');\n"
          "node('S1', S.state, 110, 150, 100, 30, 'not Japanese', '');\n"
          "const p0 = page('SD', 'opd-sd', 1, 1);\n"
          "node('S2', S.state, 110, 150, 100, 30, 'added', '');\n";
      expect(_statesOf(_generatorBoxes(js), 'Sheet Job'), ['not Japanese']);
    });
  });

  group('SD4 Skill Mapping holds the two skill rules', () {
    test('the topic step, the no-model header and Skill Proposing are gone',
        () {
      final sd4 = _sd4(opm);
      expect(sd4.toLowerCase(), isNot(contains('topic')));
      expect(sd4, isNot(contains('No AI model runs here')));
      expect(sd4, isNot(contains('Skill Proposing')));
    });

    test(
        'SD4 states the core skills, the AI sort, the sheet skill and the majority',
        () {
      final sd4 = _oneLine(_sd4(opm));
      expect(sd4, contains('PIN-18'));
      expect(sd4, contains('PIN-3'));
      expect(sd4, contains('sheet skill'));
      expect(sd4, contains('most of its items share'));
    });

    test('the design doc states the same two rules', () {
      final flat = _oneLine(design);
      expect(flat, contains('core skills'));
      expect(flat, contains('sheet skill'));
      expect(flat, contains('most of its items share'));
    });
  });

  group('the design doc names the two trees (PIN-20)', () {
    test('it holds no "Your tree"', () {
      expect(design, isNot(contains('Your tree')));
    });

    test('it names the Big tree and the Little tree', () {
      expect(design, contains('Big tree'));
      expect(design, contains('Little tree'));
    });

    test('its Delete section points at #560', () {
      expect(_deleteSection(design), contains('#560'));
      expect(design, isNot(contains('Delete Lesson 3?')));
    });

    test('the Delete slice ends at the next level 2 heading', () {
      const doc = '## A\n#560\n### Delete\nNo issue here.\n## B\n#560\n';
      expect(_deleteSection(doc), isNot(contains('#560')));
      expect(_deleteSection('### Delete\nIssue #560.\n'), contains('#560'));
    });
  });

  group('the course item rule (plan 2026-12-26, D3)', () {
    const rule = 'A course item that matches no small goal joins no sheet '
        'skill and does not vote';

    test('SD4 states it', () {
      expect(_oneLine(_sd4(opm)), contains(rule));
    });

    test('the design doc states it in the Little tree bullet', () {
      final flat = _oneLine(design);
      final bullet = flat.indexOf('**The Little tree reads an AI sort');
      expect(bullet, isNot(-1));
      final next = flat.indexOf('- **', bullet + 1);
      expect(flat.substring(bullet, next == -1 ? flat.length : next),
          contains(rule));
    });
  });
}
