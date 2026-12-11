// The goals OPM diagram stays in step with its generator and the starter tree (plan 2026-12-09
// starter tree, Task 9, D4, End state 5).
//
// These sources must agree:
// - docs/opm-goals.gen.js and the docs/opm-goals.drawio it writes: the committed diagram is a
//   fresh run of the generator,
// - the starter tree templates in lib/quiet_room/goals/starter_tree.dart: each template process
//   names its id in its cell style as `opmTemplate=<id>`, one box per template, titled with the
//   template's label, it draws a result link to the Proposed Skills object, and the Starter
//   Template object draws an instrument link to it,
// - the reference inputs Big Goal, Course and Study Record: every link they draw is an
//   instrument link, because the starter tree reads them and uses none of them up, and the same
//   for Course Files, which course reloading copies and leaves in place. Course Cache draws no
//   link out, because Lesson Catalog drops its files through Course Reloading. The readOnly set
//   keeps it, so a future link out of it must be an instrument link,
// - every link but an aggregation link, consume and result links included, has a process box
//   at one end: no procedural link joins two objects (ruling #369),
// - the OPL sentences in docs/opm-goals.md: every process box title is named in bold,
// - the Day Placing OPL sentence and the DPL box: both state the covered-skill rule of the
//   starter tree (which small goals count, the gate and start day of a later skill, the
//   left-out skill's own gate carried to it, the kanji
//   waiting skill left out), and neither keeps a stale phrase of the old rule.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/quiet_room/goals/starter_tree.dart';
import 'package:xml/xml.dart';

const String gen = 'docs/opm-goals.gen.js';
const String drawio = 'docs/opm-goals.drawio';
const String opl = 'docs/opm-goals.md';

/// The cell id of the object every template process yields.
const String proposedSkillsId = 'PROP';

/// The cell id of the object that picks which template process runs.
const String starterTemplateId = 'TPL';

/// The arrow end of an instrument link in the generator's link styles (E.instr).
const String instrumentEnd = 'endArrow=oval;endFill=0;';

/// The arrow end of a consume or result link (E.consume, E.result). An effect link has it too,
/// with a start arrow as well.
const String consumeOrResultEnd = 'endArrow=block;endFill=1;';

/// The arrow ends of an aggregation link (E.part), the one structural link the generator draws.
const String aggregationEnd = 'endArrow=none;startArrow=block;';

String _lf(String s) => s.replaceAll('\r\n', '\n');

/// [s] with markup gone, for a wording check: no Markdown bold, no HTML tags, `&#39;` read as
/// an apostrophe, runs of space as one space, and lower case.
String _plain(String s) => s
    .replaceAll('**', '')
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&#39;', "'")
    .replaceAll(RegExp(r'\s+'), ' ')
    .toLowerCase();

Map<String, String> _style(String style) => {
      for (final p in style.split(';'))
        if (p.contains('='))
          p.substring(0, p.indexOf('=')): p.substring(p.indexOf('=') + 1),
    };

/// The bold title of a cell value: the text inside its first `<b>`.
String _title(String value) {
  final m = RegExp(r'<b[^>]*>(.*?)</b>').firstMatch(value);
  return m == null ? '' : m.group(1)!;
}

/// One process ellipse of the diagram.
class Proc {
  Proc(this.page, this.id, this.title, this.style);
  final String page;
  final String id;
  final String title;
  final Map<String, String> style;
}

/// One link of the diagram.
class Link {
  Link(this.page, this.source, this.target, this.style);
  final String page;
  final String source;
  final String target;
  final String style;
}

List<Proc> processesOf(XmlDocument doc) => [
      for (final d in doc.findAllElements('diagram'))
        for (final c in d.findAllElements('mxCell'))
          if (c.getAttribute('vertex') == '1' &&
              (c.getAttribute('style') ?? '').startsWith('ellipse;'))
            Proc(
              d.getAttribute('name') ?? '',
              c.getAttribute('id') ?? '',
              _title(c.getAttribute('value') ?? ''),
              _style(c.getAttribute('style') ?? ''),
            ),
    ];

List<Link> linksOf(XmlDocument doc) => [
      for (final d in doc.findAllElements('diagram'))
        for (final c in d.findAllElements('mxCell'))
          if (c.getAttribute('edge') == '1')
            Link(
              d.getAttribute('name') ?? '',
              c.getAttribute('source') ?? '',
              c.getAttribute('target') ?? '',
              c.getAttribute('style') ?? '',
            ),
    ];

/// Every numbered sentence under an `OPL sentences:` line, continuation lines joined.
List<String> oplSentences(String md) {
  final out = <String>[];
  var inside = false;
  for (final line in md.split('\n')) {
    if (line.startsWith('## ')) {
      inside = false;
    } else if (line.trim() == 'OPL sentences:') {
      inside = true;
    } else if (inside && RegExp(r'^\d+\. ').hasMatch(line)) {
      out.add(line);
    } else if (inside &&
        out.isNotEmpty &&
        line.startsWith('   ') &&
        line.trim().isNotEmpty) {
      out[out.length - 1] = '${out.last} ${line.trim()}';
    }
  }
  return out;
}

void main() {
  final drawioText = _lf(File(drawio).readAsStringSync());
  final doc = XmlDocument.parse(drawioText);
  final procs = processesOf(doc);
  final templateProcs = [
    for (final p in procs)
      if (p.style.containsKey('opmTemplate')) p
  ];

  test('the committed .drawio is a fresh run of the generator', () {
    final dir = Directory.systemTemp.createTempSync('opm_goals_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final out = '${dir.path}${Platform.pathSeparator}fresh.drawio';
    final run =
        Process.runSync('node', [gen, out], runInShell: Platform.isWindows);
    expect(run.exitCode, 0,
        reason: 'node $gen failed (node is required): ${run.stderr}');
    expect(drawioText, _lf(File(out).readAsStringSync()),
        reason: 'run: node $gen, then commit $drawio');
  });

  test('the diagram has process boxes', () {
    expect(procs, isNotEmpty);
  });

  test('its template ids equal the starter tree templates, one box each', () {
    final ids = [for (final p in templateProcs) p.style['opmTemplate']!];
    expect(ids.toSet(), {for (final t in StarterTemplate.values) t.id});
    expect(ids.length, StarterTemplate.values.length,
        reason: 'one process box per template');
  });

  test('each template box is titled with its template label', () {
    for (final t in StarterTemplate.values) {
      final box = templateProcs.firstWhere(
          (p) => p.style['opmTemplate'] == t.id,
          orElse: () => throw TestFailure('no box for ${t.id}'));
      expect(box.title, t.label, reason: '${box.page} / ${box.id}');
    }
  });

  test('each template box yields the Proposed Skills object', () {
    final links = linksOf(doc);
    for (final p in templateProcs) {
      expect(
        links.any((l) =>
            l.page == p.page &&
            l.source == p.id &&
            l.target == proposedSkillsId),
        isTrue,
        reason: '${p.page} / ${p.id}: no link to $proposedSkillsId',
      );
    }
  });

  test('the Starter Template object picks each template box', () {
    final links = linksOf(doc);
    for (final p in templateProcs) {
      expect(
        links.any((l) =>
            l.page == p.page &&
            l.source == starterTemplateId &&
            l.target == p.id &&
            l.style.contains(instrumentEnd)),
        isTrue,
        reason: '${p.page} / ${p.id}: no instrument link from '
            '$starterTemplateId',
      );
    }
  });

  test('read-only inputs are only instruments', () {
    // The app reads these and destroys none, so no page may draw one as consumed.
    const readOnly = {
      'Big Goal',
      'Course',
      'Study Record',
      'Course Files',
      'Course Cache',
    };
    final ids = <String>{
      for (final d in doc.findAllElements('diagram'))
        for (final c in d.findAllElements('mxCell'))
          if (c.getAttribute('vertex') == '1' &&
              readOnly.contains(_title(c.getAttribute('value') ?? '')))
            '${d.getAttribute('name')}/${c.getAttribute('id')}'
    };
    expect(ids, isNotEmpty);
    final links = [
      for (final l in linksOf(doc))
        if (ids.contains('${l.page}/${l.source}')) l
    ];
    expect(links, isNotEmpty);
    final wrong = [
      for (final l in links)
        if (!l.style.contains(instrumentEnd))
          '${l.page} / ${l.source} -> ${l.target}'
    ];
    expect(wrong, isEmpty, reason: 'draw these as instr links in $gen');
  });

  test('every procedural link has a process at one end', () {
    // OPM joins two objects only by a structural link. A consume, result, effect, instrument,
    // agent or listener link always runs between an object and a process (ruling #369).
    final procIds = {for (final p in procs) '${p.page}/${p.id}'};
    final links = linksOf(doc);
    final consumeOrResult = [
      for (final l in links)
        if (l.style.contains(consumeOrResultEnd) &&
            !l.style.contains('startArrow='))
          l
    ];
    expect(consumeOrResult, isNotEmpty);
    final procedural = [
      for (final l in links)
        if (!l.style.contains(aggregationEnd)) l
    ];
    final wrong = [
      for (final l in procedural)
        if (!procIds.contains('${l.page}/${l.source}') &&
            !procIds.contains('${l.page}/${l.target}'))
          '${l.page} / ${l.source} -> ${l.target}'
    ];
    expect(wrong, isEmpty,
        reason: 'put a process between these objects in $gen');
  });

  test('every process box is named in an OPL sentence', () {
    final sentences = oplSentences(_lf(File(opl).readAsStringSync()));
    expect(sentences, isNotEmpty, reason: 'no OPL sentences in $opl');
    final missing = [
      for (final p in procs)
        if (p.title.isEmpty ||
            !sentences.any((s) => s.contains('**${p.title}**')))
          '${p.page} / ${p.id} (${p.title})'
    ];
    expect(missing, isEmpty, reason: 'name these in bold in $opl');
  });

  test('the covered-tools rule is in the Day Placing OPL and its box', () {
    // starterTree (openSkills, Tasks 10 and 14) leaves out a skill whose tools all sit in the
    // goal's small goals that are active and not done, locked or not. A later skill gated on it
    // gates on each existing small goal that holds any of its tools and starts after its end
    // day (#376), and gates on the left-out skill's own gate too (#382). A Read a book tree
    // leaves out its kanji waiting skill when an existing small goal waits on kanji items
    // (#377). The OPL and the DPL box both state each clause (#375).
    const clauses = [
      'active and not done, locked or not',
      'gates on the existing small goal',
      "and on the left-out skill's own gate",
      'starts after its end day',
      'waits on kanji items',
    ];
    final sentences = oplSentences(_lf(File(opl).readAsStringSync()));
    final dayPlacing = [
      for (final s in sentences)
        if (s.contains('**Day Placing**')) _plain(s)
    ];
    expect(dayPlacing, hasLength(1),
        reason: 'one Day Placing sentence in $opl');
    final dpl = [
      for (final c in doc.findAllElements('mxCell'))
        if (c.getAttribute('id') == 'DPL') _plain(c.getAttribute('value') ?? '')
    ];
    expect(dpl, hasLength(1), reason: 'one DPL cell in $drawio');
    for (final clause in clauses) {
      expect(dayPlacing.single, contains(clause),
          reason: 'the Day Placing sentence in $opl lost "$clause"');
      expect(dpl.single, contains(clause),
          reason: 'the DPL cell in $gen lost "$clause"');
    }
    // "Gates on its gate" was the rule before #376 (the gate alone, with no existing small
    // goal). The rule now names the left-out skill's own gate beside the small goal (#382), so
    // the bare old phrase stays stale. "Open" alone would leave locked
    // skills out (GoalSnapshot.openSmallGoals), which the starter tree counts.
    for (final stale in ['gates on its gate', 'open small goal']) {
      expect(dayPlacing.single, isNot(contains(stale)),
          reason: 'the Day Placing sentence in $opl still says "$stale"');
      expect(dpl.single, isNot(contains(stale)),
          reason: 'the DPL cell in $gen still says "$stale"');
    }
  });

  test('Starter Tree Building names the Small Goals it reads in the SD', () {
    // starterTree reads the goal's existing small goals through openSkills, active and not
    // done, locked or not, so the parent process lists them as an input, as SD1 sentence 8 does.
    final sentences = oplSentences(_lf(File(opl).readAsStringSync()));
    final building = sentences
        .where((s) => s.contains('**Starter Tree Building** requires'));
    expect(building, hasLength(1),
        reason: 'one "Starter Tree Building requires" sentence in $opl');
    expect(building.single, contains('**Small Goals**'),
        reason: 'the Starter Tree Building sentence in $opl lost Small Goals');
    expect(
        _plain(building.single),
        contains('small goals of the same big goal that are active and not '
            'done, locked or not'),
        reason: 'the Starter Tree Building sentence in $opl must say which '
            'small goals it reads (#375)');
  });
}
