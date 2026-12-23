// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// Tap a word for its English (design update plan 2026-12-06, Task 15, #325).
//
// A Japanese sentence on a card already spaces its words, so each chunk between two spaces is
// one word with what follows it: いぬが, のんで, すきなんです. [WordGlossary.lookup] finds the
// course word a chunk starts with:
//
// * the chunk loses its punctuation, then a trailing particle (が, を, から) when one is there;
// * a course word is known by its own kana and by the forms it takes in a sentence: a verb
//   in its ます form or its dictionary form gives its stems, て form, た form, ない form and
//   the rest ([_verbForms]), and an い adjective gives its く, かった and くて forms;
// * the chunk matches the longest form it starts with, when what is left is empty or a known
//   ending (です, んです, なんです). So すきなんです is すき, and ほんとうに is not ほん.
//
// A chunk with no match is plain text. [GlossedText] draws the sentence: a matched chunk is
// tappable, with a dotted underline, and a tap shows its English in a small popup and calls
// [WordGlossScope.onGloss]. A tap never shows the card's own answer: a chunk that holds the
// blank (＿＿) stays plain, and so does a chunk whose word is one of the scope's hidden forms
// (the card's answers, a word card's target word).
//
// A tap is a hint. The host (the Review session) marks the card glossed, and passes its draft
// through [afterWordGloss]: a right answer after it is written hinted, so it earns no tick, in
// every format. That is the existing hinted grade and hint level, with no new field, so the
// mastery rule is unchanged and the result card shows its "Right with a hint" line (#319).
// A probe with no [WordGlossScope] above it draws its sentence as plain text.

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show qrText;
import '/components/pages/quiet_room_mastery/attempt.dart' show Grade, ItemKind;
import '/components/pages/quiet_room_mastery/drill_recorder.dart'
    show DrillAnswer;
import '/components/pages/quiet_room_mastery/item_catalog.dart';
import '/flutter_flow/quiet_room.dart';

/// The key of the popup that shows a tapped word's English.
const Key kWordGlossPopupKey = ValueKey('word-gloss-popup');

/// Particles a chunk may end with, longest first, so から goes before か.
const List<String> _kParticles = [
  'から', 'まで', 'より', 'には', 'では', 'へは', 'とは', 'にも', 'でも', 'とか', //
  'が', 'を', 'は', 'に', 'で', 'と', 'も', 'の', 'へ', 'や', 'か', 'ね', 'よ',
];

/// What may follow a course word's form inside one chunk: nothing, or a sentence ending.
const Set<String> _kEndings = {
  '', 'です', 'でした', 'ですか', 'ですね', 'ですよ', 'だ', 'だった', 'な', 'なんです', //
  'なんですか', 'んです', 'んですか', 'でしょう', 'じゃない', 'じゃありません',
  'ではありません', 'じゃなかった',
};

/// Punctuation a chunk drops before the lookup.
final RegExp _kPunctuation = RegExp(r'[。、．，！？!?.,「」『』（）()〜~…・：:；;]');

/// The blank of a fill card: a chunk that holds it is part of the answer.
final RegExp _kBlank = RegExp(r'[＿_]');

/// The ます-form stem's last kana and the dictionary ending of a godan verb (のみ → のむ).
const Map<String, String> _kGodanFromI = {
  'い': 'う', 'き': 'く', 'ぎ': 'ぐ', 'し': 'す', 'ち': 'つ', //
  'に': 'ぬ', 'び': 'ぶ', 'み': 'む', 'り': 'る',
};

/// A godan verb's dictionary ending and its stems: i, a, e, o, て, た.
const Map<String, List<String>> _kGodanStems = {
  'う': ['い', 'わ', 'え', 'お', 'って', 'った'],
  'く': ['き', 'か', 'け', 'こ', 'いて', 'いた'],
  'ぐ': ['ぎ', 'が', 'げ', 'ご', 'いで', 'いだ'],
  'す': ['し', 'さ', 'せ', 'そ', 'して', 'した'],
  'つ': ['ち', 'た', 'て', 'と', 'って', 'った'],
  'ぬ': ['に', 'な', 'ね', 'の', 'んで', 'んだ'],
  'ぶ': ['び', 'ば', 'べ', 'ぼ', 'んで', 'んだ'],
  'む': ['み', 'ま', 'め', 'も', 'んで', 'んだ'],
  'る': ['り', 'ら', 'れ', 'ろ', 'って', 'った'],
};

const List<String> _kMasuEndings = [
  'ます', 'ました', 'ません', 'ませんでした', 'ましょう', 'たい', 'たくない', 'ながら', //
];

/// Kana of the e row and the i row, whose last kana before る marks an ichidan verb.
const String _kIchidanRow = 'いきぎしじちにひびぴみりえけげせぜてでねへべぺめれ';

/// One course word: its kana as the course writes it, and its English.
typedef GlossWord = ({String kana, String gloss});

/// One looked-up chunk: the course word it starts with and its English.
typedef GlossMatch = ({String kana, String gloss});

/// The course words a sentence's chunks are looked up in.
class WordGlossary {
  ///
  /// A form goes to the first word that claims it, in tiers ([_formTiers]): every word's own
  /// kana and base first, then the forms of its own reading, and last the forms of a verb's
  /// other reading, which only fill forms no word claimed. So the phantom かいて of かいます
  /// never shadows the real て form of かきます, in either course order.
  WordGlossary(Iterable<GlossWord> words) {
    final entries = [
      for (final w in words)
        if (w.kana.trim().isNotEmpty && w.gloss.trim().isNotEmpty)
          (
            kana: w.kana.trim(),
            gloss: w.gloss.trim(),
            tiers: _formTiers(w.kana.trim(), w.gloss.trim()),
          ),
    ];
    for (var t = 0; t < 3; t++) {
      for (final (:kana, :gloss, :tiers) in entries) {
        for (final f in tiers[t]) {
          final at = _forms[f];
          if (at == null) {
            _forms[f] = (kana: kana, gloss: gloss);
          } else if (at.kana == kana &&
              !at.gloss.split(' / ').contains(gloss)) {
            // One spelling, two words (はし: bridge, chopsticks): both meanings.
            _forms[f] = (kana: kana, gloss: '${at.gloss} / $gloss');
          }
        }
      }
    }
  }

  /// The glossary of every course word item of [catalog]: its kana and the meaning its card
  /// asks.
  ///
  /// A word of the learner's own sheet ([ItemDef.sheetId]) is left out. Its title is the
  /// word as the sheet writes it, and its probes ask with that same word, so it holds no
  /// English to show.
  factory WordGlossary.fromCatalog(ItemCatalog catalog) => WordGlossary([
        for (final item in catalog.ofKind(ItemKind.word))
          if (item.sheetId == null && item.probes.isNotEmpty)
            (
              kana: item.title,
              gloss:
                  (item.probes.where((p) => p.template == 'card').firstOrNull ??
                          item.probes.first)
                      .text,
            ),
      ]);

  /// Every form a sentence may hold, to the word it belongs to.
  final Map<String, GlossMatch> _forms = {};

  /// The course word [chunk] starts with, or null when it has none, holds a blank or is
  /// [hidden]: a chunk whose word, or whose own text, is one of the [hidden] forms stays
  /// plain, so a tap never shows the card's answer.
  GlossMatch? lookup(String chunk, {Set<String> hidden = const {}}) {
    if (_kBlank.hasMatch(chunk)) return null;
    final core =
        chunk.replaceAll(_kPunctuation, '').replaceAll(RegExp(r'\s'), '');
    if (core.isEmpty) return null;
    final cores = [
      core,
      for (final p in _kParticles)
        if (core.length > p.length && core.endsWith(p))
          core.substring(0, core.length - p.length),
    ];
    for (final c in cores) {
      final match = _longest(c);
      if (match == null) continue;
      if (hidden.contains(match.kana) ||
          hidden.contains(c) ||
          hidden.contains(core)) {
        return null;
      }
      return match;
    }
    return null;
  }

  /// The word of the longest form [s] starts with, followed by nothing or a known ending.
  GlossMatch? _longest(String s) {
    for (var end = s.length; end > 0; end--) {
      final hit = _forms[s.substring(0, end)];
      if (hit != null && _kEndings.contains(s.substring(end))) return hit;
    }
    return null;
  }
}

/// The forms a course word takes in a sentence, in the three tiers [WordGlossary] registers
/// in order: its own kana and its base (without a trailing です); the forms of its own
/// reading (an い adjective's forms, a ます form's first reading, a dictionary form with one
/// reading); the forms of every other verb reading, which may be phantom forms of a reading
/// the verb does not have.
List<Set<String>> _formTiers(String kana, String gloss) {
  final base = kana.endsWith('です') && kana.length > 2
      ? kana.substring(0, kana.length - 2)
      : kana;
  final own = <String>{};
  final other = <String>{};
  final verb = base.endsWith('ます') || gloss.toLowerCase().startsWith('to ');
  if (verb) {
    // A ます form's first reading is its own. A dictionary form with two readings (かえる:
    // godan go home, ichidan change) has no own reading, so both fill only unclaimed forms.
    final readings = _readings(base);
    final sure = base.endsWith('ます') || readings.length == 1;
    for (final (i, r) in readings.indexed) {
      (i == 0 && sure ? own : other)
          .addAll(_verbForms(r.dict, ichidan: r.ichidan));
    }
  } else if (base.endsWith('い') && base.length >= 2) {
    final stem = base.substring(0, base.length - 1);
    for (final e in const ['く', 'くない', 'くなかった', 'かった', 'くて', 'ければ', 'くありません']) {
      own.add('$stem$e');
    }
  }
  return [
    {kana, base},
    own,
    other,
  ];
}

/// The readings a verb written [v] may have, its likelier one first. From a ます form: an
/// e-row stem is ichidan (たべます → たべる), and an i-row stem is godan first, then ichidan
/// (のみます → のむ, のみる). A dictionary form ending in る after an e-row or i-row kana is
/// ichidan first, then godan (たべる, かえる). Irregular: きます is くる, します is する.
List<({String dict, bool ichidan})> _readings(String v) {
  if (!v.endsWith('ます')) {
    final ambiguous = v.length >= 2 &&
        v.endsWith('る') &&
        !v.endsWith('する') &&
        !v.endsWith('くる') &&
        _kIchidanRow.contains(v.substring(v.length - 2, v.length - 1));
    return [
      if (ambiguous) (dict: v, ichidan: true),
      (dict: v, ichidan: false),
    ];
  }
  final stem = v.substring(0, v.length - 2);
  if (stem.isEmpty) return const [];
  if (stem == 'き') return const [(dict: 'くる', ichidan: false)];
  if (stem.endsWith('し')) {
    return [
      (dict: '${stem.substring(0, stem.length - 1)}する', ichidan: false),
      if (stem.length > 1) (dict: '$stemる', ichidan: true),
    ];
  }
  final last = stem.substring(stem.length - 1);
  final head = stem.substring(0, stem.length - 1);
  return [
    if (_kGodanFromI.containsKey(last) && head.isNotEmpty)
      (dict: '$head${_kGodanFromI[last]}', ichidan: false),
    if (_kIchidanRow.contains(last)) (dict: '$stemる', ichidan: true),
  ];
}

/// The forms of the verb whose dictionary form is [d], read as an ichidan verb when
/// [ichidan], else as a godan verb (する and くる verbs are irregular either way).
Set<String> _verbForms(String d, {required bool ichidan}) {
  final out = <String>{d};
  if (d.endsWith('する')) {
    final p = d.substring(0, d.length - 2);
    for (final e in const [
      'する', 'します', 'しました', 'しません', 'しませんでした', 'しましょう', 'して', //
      'した', 'しない', 'しなかった', 'すれば', 'しよう', 'したい', 'できる', 'できます',
    ]) {
      out.add('$p$e');
    }
    return out;
  }
  if (d.endsWith('くる')) {
    final p = d.substring(0, d.length - 2);
    for (final e in const [
      'くる', 'きます', 'きました', 'きません', 'きて', 'きた', 'こない', 'くれば', //
      'こられる', 'こられます', 'こよう', 'きたい',
    ]) {
      out.add('$p$e');
    }
    return out;
  }
  if (d.length < 2) return out;
  final last = d.substring(d.length - 1);
  final head = d.substring(0, d.length - 1);
  // Ichidan: drop る. Every る verb whose kana before る is on the e or i row may be one.
  if (ichidan) {
    if (last == 'る' && _kIchidanRow.contains(head.substring(head.length - 1))) {
      for (final e in [
        ..._kMasuEndings, 'る', 'て', 'た', 'たら', 'ない', 'なかった', 'なくて', 'れば', //
        'られる', 'られます', 'させる', 'よう',
      ]) {
        out.add('$head$e');
      }
    }
    return out;
  }
  final stems = _kGodanStems[last];
  if (stems == null) return out;
  final [i, a, e, o, te, ta] = stems;
  // いく is the one godan verb with a って form from く.
  final irregular = d == 'いく';
  final teForm = irregular ? 'って' : te;
  final taForm = irregular ? 'った' : ta;
  for (final m in _kMasuEndings) {
    out.add('$head$i$m');
  }
  for (final x in const ['ない', 'なかった', 'なくて', 'れる', 'れます', 'せる', 'せます']) {
    out.add('$head$a$x');
  }
  for (final x in const ['ば', 'る', 'ます', 'ました', 'ません', 'ない']) {
    out.add('$head$e$x');
  }
  out
    ..add('$head$oう')
    ..add('$head$teForm')
    ..add('$head$taForm')
    ..add('$head$taFormら');
  return out;
}

/// The draft [d] after a tap on a word of its card (Task 15): the tap is a hint, so a right
/// answer is written hinted and earns no tick, in every format. The hint level is at least 1,
/// the existing hint mark, so the answer reads as one with help everywhere a hint does. A
/// spoken close loses its close mark, because help came first. Every other field is kept.
DrillAnswer afterWordGloss(DrillAnswer d) => DrillAnswer(
      itemId: d.itemId,
      probeId: d.probeId,
      template: d.template,
      grade: d.grade == Grade.clear ? Grade.hinted : d.grade,
      production: d.production,
      selfGraded: d.selfGraded,
      hintLevel: math.max(1, d.hintLevel),
      revealed: d.revealed,
      sayIt: d.sayIt,
      answerShown: d.answerShown,
      atUtc: d.atUtc,
      lookedAtLesson: d.lookedAtLesson,
    );

/// The forms a card on [item] must never gloss: every answer of its probes, and a word's own
/// kana, so the target word on a recall card stays plain.
Set<String> glossHiddenOf(ItemDef item) => {
      if (item.kind == ItemKind.word) item.title.trim(),
      for (final p in item.probes)
        if (p.answer.trim().isNotEmpty && p.template != 'hear') p.answer.trim(),
    };

/// Puts word glosses on the card sentences below it: the [glossary] to look in, the
/// [hidden] forms that stay plain, and [onGloss], called on every tap.
class WordGlossScope extends InheritedWidget {
  const WordGlossScope({
    super.key,
    required this.glossary,
    required this.onGloss,
    this.hidden = const {},
    required super.child,
  });

  final WordGlossary glossary;
  final Set<String> hidden;
  final VoidCallback onGloss;

  static WordGlossScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WordGlossScope>();

  @override
  bool updateShouldNotify(WordGlossScope old) =>
      !identical(glossary, old.glossary) ||
      !setEquals(hidden, old.hidden) ||
      onGloss != old.onGloss;
}

/// [text] in [style], with a [WordGlossScope] above it: each chunk with a course word is
/// tappable and shows its English in a small popup. With no scope it is plain [Text].
class GlossedText extends StatelessWidget {
  const GlossedText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scope = WordGlossScope.maybeOf(context);
    if (scope == null) return Text(text, style: style);
    return _GlossedSentence(
      text: text,
      style: style,
      glossary: scope.glossary,
      hidden: scope.hidden,
      onGloss: scope.onGloss,
    );
  }
}

class _GlossedSentence extends StatefulWidget {
  const _GlossedSentence({
    required this.text,
    required this.style,
    required this.glossary,
    required this.hidden,
    required this.onGloss,
  });

  final String text;
  final TextStyle style;
  final WordGlossary glossary;
  final Set<String> hidden;
  final VoidCallback onGloss;

  @override
  State<_GlossedSentence> createState() => _GlossedSentenceState();
}

/// One piece of the sentence: a chunk with its word, or a gap or a plain chunk.
typedef _Piece = ({String text, GlossMatch? match, TapGestureRecognizer? tap});

class _GlossedSentenceState extends State<_GlossedSentence> {
  final OverlayPortalController _popup = OverlayPortalController();
  List<_Piece> _pieces = const [];
  String? _shown;
  Offset _at = Offset.zero;

  @override
  void initState() {
    super.initState();
    _split();
  }

  @override
  void didUpdateWidget(_GlossedSentence old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text ||
        !identical(old.glossary, widget.glossary) ||
        !setEquals(old.hidden, widget.hidden)) {
      _dispose();
      _split();
    }
  }

  @override
  void dispose() {
    _dispose();
    super.dispose();
  }

  void _dispose() {
    for (final p in _pieces) {
      p.tap?.dispose();
    }
  }

  void _split() {
    final out = <_Piece>[];
    var from = 0;
    for (final m in RegExp(r'[^\s　]+').allMatches(widget.text)) {
      if (m.start > from) {
        out.add((
          text: widget.text.substring(from, m.start),
          match: null,
          tap: null
        ));
      }
      final chunk = m.group(0)!;
      final match = widget.glossary.lookup(chunk, hidden: widget.hidden);
      out.add((
        text: chunk,
        match: match,
        tap: match == null
            ? null
            : (TapGestureRecognizer()
              ..onTapUp = (d) => _open(match.gloss, d.globalPosition)),
      ));
      from = m.end;
    }
    if (from < widget.text.length) {
      out.add((text: widget.text.substring(from), match: null, tap: null));
    }
    _pieces = out;
  }

  void _open(String gloss, Offset at) {
    setState(() {
      _shown = gloss;
      _at = at;
    });
    _popup.show();
    widget.onGloss();
  }

  void _close() {
    if (!_popup.isShowing) return;
    _popup.hide();
    if (mounted) setState(() => _shown = null);
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    final tappable = widget.style.copyWith(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dotted,
      decorationColor: t.inkMuted,
    );
    return OverlayPortal(
      controller: _popup,
      overlayChildBuilder: (overlayContext) {
        final box =
            Overlay.of(context).context.findRenderObject() as RenderBox?;
        final local = box?.globalToLocal(_at) ?? _at;
        final width = box?.size.width ?? MediaQuery.sizeOf(context).width;
        const maxWidth = 240.0;
        final left = (local.dx - 16)
            .clamp(8.0, math.max(8.0, width - maxWidth - 8))
            .toDouble();
        return Positioned(
          left: left,
          top: local.dy + 14,
          child: TapRegion(
            onTapOutside: (_) => _close(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxWidth),
              child: Material(
                elevation: 3,
                color: t.surfaceRaised,
                borderRadius: BorderRadius.circular(QuietRoomMetrics.radiusSm),
                child: InkWell(
                  onTap: _close,
                  borderRadius:
                      BorderRadius.circular(QuietRoomMetrics.radiusSm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: QuietRoomMetrics.space12, vertical: 8),
                    child: Text(_shown ?? '',
                        key: kWordGlossPopupKey,
                        style: qrText(t,
                            size: 15, weight: FontWeight.w600, color: t.ink)),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: Text.rich(TextSpan(style: widget.style, children: [
        for (final p in _pieces)
          TextSpan(
              text: p.text,
              style: p.tap == null ? null : tappable,
              recognizer: p.tap),
      ])),
    );
  }
}
