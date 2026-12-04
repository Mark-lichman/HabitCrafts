// HAND-WRITTEN. Experiment screen on the exp/extraction-lab branch. Never merged, never shipped.
//
// The Extraction lab: each Minna deck slide beside what each prompt variant extracted from it,
// so Mark can judge the variants against the source. pipeline/jp/lab/run.py export writes the
// one file it reads, assets/lessons/lab/lab.json, and the slide images under
// assets/lessons/lab/img/.
//
// Each extracted item gets Keep or Reject. The marks stay on this device (shared_preferences)
// and "Copy marks" puts them on the clipboard as JSON: they become the gold set for the next
// round of prompt tuning.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '/flutter_flow/quiet_room.dart';
import '../quiet_room_grammar/jp_study_kit.dart';

const String _kMarksKey = 'lab.extraction.marks';

class ExtractionLabWidget extends StatefulWidget {
  const ExtractionLabWidget({super.key});

  static String routeName = 'ExtractionLab';
  static String routePath = '/extractionLab';

  @override
  State<ExtractionLabWidget> createState() => _ExtractionLabWidgetState();
}

class _ExtractionLabWidgetState extends State<ExtractionLabWidget> {
  Map<String, dynamic>? _lab;
  Object? _error;
  int _lessonIx = 0;
  String _variant = 'A';
  bool _onlyIssues = false;
  Map<String, String> _marks = {}; // "<variant>|<page key>|<item>" -> keep | reject

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString('assets/lessons/lab/lab.json');
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kMarksKey);
      setState(() {
        _lab = jsonDecode(raw) as Map<String, dynamic>;
        if (saved != null) {
          _marks = Map<String, String>.from(jsonDecode(saved) as Map);
        }
      });
    } catch (e) {
      setState(() => _error = e);
    }
  }

  Future<void> _mark(String key, String value) async {
    setState(() {
      if (_marks[key] == value) {
        _marks.remove(key);
      } else {
        _marks[key] = value;
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kMarksKey, jsonEncode(_marks));
  }

  Future<void> _copyMarks() async {
    await Clipboard.setData(ClipboardData(
        text: const JsonEncoder.withIndent(' ').convert(_marks)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Copied ${_marks.length} marks')));
  }

  List<dynamic> get _lessons => (_lab?['lessons'] as List?) ?? const [];
  Map<String, dynamic> get _lesson => _lessons[_lessonIx] as Map<String, dynamic>;

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return Scaffold(
      backgroundColor: t.canvas,
      appBar: AppBar(
        backgroundColor: t.canvas,
        surfaceTintColor: t.canvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: t.ink, size: 22),
          onPressed: () => Navigator.of(context).maybePop(),
          tooltip: 'Back',
        ),
        title: Text('Extraction lab', style: qrTitle(t, size: 22)),
        actions: [
          TextButton.icon(
            onPressed: _copyMarks,
            icon: Icon(Icons.copy, size: 16, color: t.brand600),
            label: Text('Copy marks (${_marks.length})',
                style: qrText(t, color: t.brand600, weight: FontWeight.w600)),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _lab == null
          ? Center(
              child: Text(_error == null ? 'Loading…' : 'Could not load lab.json: $_error',
                  style: qrText(t)))
          : _body(t),
    );
  }

  Widget _body(QuietRoomTokens t) {
    final lesson = _lesson;
    final variants = (lesson['scores'] as Map).keys.cast<String>().toList()..sort();
    if (!variants.contains(_variant)) _variant = variants.first;
    final pages = (lesson['pages'] as List).cast<Map<String, dynamic>>();
    final shown = _onlyIssues ? pages.where((p) => _hasIssue(p)).toList() : pages;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < _lessons.length; i++)
            ChoiceChip(
              label: Text('第${_lessons[i]['lesson']}課'),
              selected: i == _lessonIx,
              onSelected: (_) => setState(() => _lessonIx = i),
            ),
        ]),
        const SizedBox(height: 14),
        _scoreTable(t, lesson, variants),
        const SizedBox(height: 10),
        _instructions(t),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('Show variant:', style: qrText(t, weight: FontWeight.w600)),
          for (final v in variants)
            ChoiceChip(
              label: Text(v),
              selected: v == _variant,
              onSelected: (_) => setState(() => _variant = v),
            ),
          const SizedBox(width: 12),
          FilterChip(
            label: const Text('Only slides with an issue'),
            selected: _onlyIssues,
            onSelected: (x) => setState(() => _onlyIssues = x),
          ),
        ]),
        const SizedBox(height: 6),
        Text('${shown.length} of ${pages.length} slides', style: qrText(t, size: 12.5, color: t.inkMuted)),
        const SizedBox(height: 10),
        for (final p in shown) _pageCard(t, p),
      ],
    );
  }

  bool _hasIssue(Map<String, dynamic> p) {
    final v = (p['variants'] as Map)[_variant] as Map?;
    if (v == null) return false;
    final judge = v['judge'] as Map?;
    final wrong = ((judge?['verdicts'] as List?) ?? const [])
        .any((x) => x['verdict'] != 'right');
    return wrong ||
        ((judge?['missing'] as List?)?.isNotEmpty ?? false) ||
        ((v['missed'] as List?)?.isNotEmpty ?? false) ||
        ((v['mismatch'] as List?)?.isNotEmpty ?? false) ||
        v['error'] != null;
  }

  Widget _scoreTable(QuietRoomTokens t, Map<String, dynamic> lesson, List<String> variants) {
    final scores = lesson['scores'] as Map;
    final models = lesson['models'] as Map;
    final costs = (_lab!['costs'] as Map?) ?? const {};
    String f(dynamic x) => x == null ? '–' : (x is double ? x.toStringAsFixed(2) : '$x');
    String usd(dynamic x, [int digits = 2]) =>
        x == null ? '–' : '\$${(x as num).toStringAsFixed(digits)}';
    TableRow row(List<String> cells, {bool head = false}) => TableRow(
          children: [
            for (final c in cells)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
                child: Text(c,
                    style: qrText(t,
                        size: 12.5,
                        weight: head ? FontWeight.w600 : FontWeight.w400,
                        color: head ? t.inkStrong : t.ink)),
              ),
          ],
        );
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusSm),
      ),
      padding: const EdgeInsets.all(8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          children: [
            row(['Variant', 'Model', 'This lesson', 'Per slide', 'All Minna decks',
                'Tuning (once)', 'Langoal found', 'Meaning agrees', 'Judge score',
                'Judged right / wrong / unsure', 'Judge says missing', 'Words', 'Grammar'],
                head: true),
            for (final v in variants)
              row([
                v,
                '${models[v]}',
                usd(scores[v]['cost'], 3),
                usd((costs[v] as Map?)?['cost_per_slide'], 4),
                usd((costs[v] as Map?)?['corpus_cost']),
                usd((costs[v] as Map?)?['tuning_cost']),
                f(scores[v]['recall']),
                f(scores[v]['gloss_agree']),
                f(scores[v]['judge_score']),
                '${scores[v]['judge_right']} / ${scores[v]['judge_wrong']} / ${scores[v]['judge_unsure']}'
                    '${scores[v]['questions'] != null ? '\nquestions ${scores[v]['q_right']} / ${scores[v]['q_wrong']} / ${scores[v]['q_unsure']}' : ''}',
                f(scores[v]['judge_missing']),
                f(scores[v]['words']),
                f(scores[v]['grammar']),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _instructions(QuietRoomTokens t) {
    final instr = (_lab!['instructions'] as Map?) ?? const {};
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text('The prompts (A: baseline, A2: refined, A3: A2 plus picture slides, B: after GEPA)',
          style: qrText(t, weight: FontWeight.w600)),
      children: [
        for (final e in instr.entries)
          if (e.value != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              color: t.surfaceTinted,
              child: SelectableText('${e.key}:\n${e.value}', style: qrText(t, size: 12.5)),
            ),
      ],
    );
  }

  Widget _pageCard(QuietRoomTokens t, Map<String, dynamic> p) {
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.asset('assets/lessons/lab/img/${p['image']}', fit: BoxFit.contain),
    );
    final panel = _variantPanel(t, p);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: _hasIssue(p) ? t.amber700 : t.border),
        borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusSm),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${p['deck']} · slide ${p['page']}',
            style: qrText(t, size: 12.5, color: t.inkMuted, weight: FontWeight.w600)),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, c) {
          if (c.maxWidth < 900) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [image, const SizedBox(height: 10), panel]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: image),
            const SizedBox(width: 16),
            Expanded(flex: 5, child: panel),
          ]);
        }),
      ]),
    );
  }

  Widget _variantPanel(QuietRoomTokens t, Map<String, dynamic> p) {
    final v = (p['variants'] as Map)[_variant] as Map<String, dynamic>?;
    if (v == null) return Text('No result for $_variant', style: qrText(t));
    final judge = v['judge'] as Map?;
    final verdicts = ((judge?['verdicts'] as List?) ?? const []).cast<Map>();
    final words = ((v['words'] as List?) ?? const []).cast<Map>();
    final grammar = ((v['grammar'] as List?) ?? const []).cast<Map>();
    final langoal = ((p['langoal'] as List?) ?? const []).cast<Map>();
    final missed = ((v['missed'] as List?) ?? const []).cast<String>().toSet();
    final mismatch = ((v['mismatch'] as List?) ?? const []).cast<Map>();
    Map? verdictFor(String item) =>
        verdicts.cast<Map?>().firstWhere((x) => x!['item'] == item, orElse: () => null);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (v['error'] != null)
        Text('Extraction failed: ${v['error']}', style: qrText(t, color: t.clay600)),
      _section(t, 'Words (${words.length})'),
      if (words.isEmpty) Text('None', style: qrText(t, color: t.inkMuted)),
      for (final w in words)
        _itemRow(t, p['key'] as String, 'word: ${w['kana']} = ${w['gloss']}',
            '${w['kana']}${w['masu_form'] != null ? ' (${w['masu_form']})' : ''}  =  ${w['gloss']}',
            sub: 'meaning from ${w['gloss_from']}',
            verdict: verdictFor('word: ${w['kana']} = ${w['gloss']}')),
      _section(t, 'Grammar (${grammar.length})'),
      if (grammar.isEmpty) Text('None', style: qrText(t, color: t.inkMuted)),
      for (final g in grammar) ...[
        _itemRow(t, p['key'] as String, 'grammar: ${g['pattern']}: ${g['explain']}',
            '${g['pattern']}',
            sub: '${g['explain']}',
            verdict: verdictFor('grammar: ${g['pattern']}: ${g['explain']}')),
        for (final ex in ((g['examples'] as List?) ?? const []).cast<Map>())
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 2),
            child: Text('${ex['jp']}  ·  ${ex['en']}', style: qrText(t, size: 13, color: t.inkMuted)),
          ),
        for (final (i, q) in (((g['socratic'] as Map?)?['questions'] as List?) ?? const [])
            .cast<Map>()
            .indexed)
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: _itemRow(t, p['key'] as String, 'question: ${g['pattern']}: ${q['question']}',
                '${q['kind']}: ${q['question']}',
                sub: '→ ${q['answer']}',
                verdict: _questionVerdict(g, i)),
          ),
      ],
      if (((judge?['missing'] as List?) ?? const []).isNotEmpty) ...[
        _section(t, 'Judge says the slide also teaches'),
        for (final m in (judge!['missing'] as List))
          Text('• $m', style: qrText(t, size: 13, color: t.amber750)),
      ],
      if (langoal.isNotEmpty) ...[
        _section(t, 'Langoal words on this slide'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final g in langoal)
            Chip(
              visualDensity: VisualDensity.compact,
              backgroundColor: missed.contains(g['kana']) ? t.claySurface : t.sage100,
              label: Text(
                  '${g['kana']} = ${g['gloss']}${missed.contains(g['kana']) ? '  (missed)' : ''}',
                  style: qrText(t, size: 12.5)),
            ),
        ]),
        for (final m in mismatch)
          Text('Meaning differs: ${m['kana']} extracted "${m['ours']}", Langoal "${m['langoal']}"',
              style: qrText(t, size: 12.5, color: t.amber750)),
      ],
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('Slide text layer', style: qrText(t, size: 12.5, color: t.inkMuted)),
        children: [
          SelectableText((p['text'] as String?)?.isNotEmpty == true ? p['text'] as String : '(empty: picture only)',
              style: qrText(t, size: 12.5)),
        ],
      ),
    ]);
  }

  /// The question judge returns one verdict per question, in the questions' order.
  Map? _questionVerdict(Map g, int i) {
    final vs = (((g['socratic'] as Map?)?['judge'] as Map?)?['verdicts'] as List?) ?? const [];
    return i < vs.length ? vs[i] as Map : null;
  }

  Widget _section(QuietRoomTokens t, String label) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 4),
        child: Text(label, style: qrText(t, size: 13, weight: FontWeight.w700, color: t.inkStrong)),
      );

  Widget _itemRow(QuietRoomTokens t, String pageKey, String itemKey, String title,
      {String? sub, Map? verdict}) {
    final key = '$_variant|$pageKey|$itemKey';
    final mark = _marks[key];
    final v = verdict?['verdict'] as String?;
    final (Color bg, Color fg, String label) = switch (v) {
      'right' => (t.sage100, t.sage700, 'judge: right'),
      'wrong' => (t.claySurface, t.clay600, 'judge: wrong'),
      'unsure' => (t.amberSurface, t.amber750, 'judge: unsure'),
      _ => (t.surfaceTinted, t.inkMuted, 'not judged'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(title, style: qrText(t, size: 14.5, weight: FontWeight.w600)),
            if (sub != null) Text(sub, style: qrText(t, size: 12.5, color: t.inkMuted)),
            Tooltip(
              message: '${verdict?['why'] ?? ''}',
              child: Container(
                margin: const EdgeInsets.only(top: 3),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
                child: Text(
                    v == null || v == 'right' ? label : '$label · ${verdict?['why'] ?? ''}',
                    style: qrText(t, size: 12, color: fg)),
              ),
            ),
          ]),
        ),
        IconButton(
          tooltip: 'Keep',
          icon: Icon(mark == 'keep' ? Icons.check_circle : Icons.check_circle_outline,
              color: mark == 'keep' ? t.sage700 : t.inkSubtle, size: 20),
          onPressed: () => _mark(key, 'keep'),
        ),
        IconButton(
          tooltip: 'Reject',
          icon: Icon(mark == 'reject' ? Icons.cancel : Icons.cancel_outlined,
              color: mark == 'reject' ? t.clay600 : t.inkSubtle, size: 20),
          onPressed: () => _mark(key, 'reject'),
        ),
      ]),
    );
  }
}
