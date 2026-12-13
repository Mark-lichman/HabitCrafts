// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The meaning of an item, and a label that tells two words with the same kana apart
// (onboarding plan 2026-12-11, Task 5, #396).
//
// A word item is titled by its kana alone, so two course words with one kana (見ます and
// 診ます, both みます) look the same in every list. [ItemWords] looks up a word item's
// [JpWord] by its item id ([JpWord.itemId]), for its English ([JpWord.gloss]) and its kanji
// form ([JpWord.kanji]). The item page shows both.
//
// A list labels each item with [itemListLabel]. A word whose kana another word in the same
// list shares gets its English beside it: `みます (to see)`. Every other item keeps its plain
// heading. [itemMeaning] reads the English from the item's [JpWord] when one is known, else
// from the item's own card, which shows the same English, so a list needs no words file.

import '/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart'
    show itemHeading;
import '/components/pages/quiet_room_mastery/attempt.dart' show ItemKind;
import '/components/pages/quiet_room_mastery/item_catalog.dart'
    show ItemDef, ProbeDef;
import 'lesson_catalog.dart';

/// Every course word by its item id.
class ItemWords {
  /// The first word to claim an item id keeps it, as the item catalog's ids are unique.
  ItemWords(Iterable<JpWord> words) {
    for (final w in words) {
      _byItemId.putIfAbsent(w.itemId, () => w);
    }
  }

  /// The words of the parsed words file.
  factory ItemWords.of(JpLessonsDoc lessons) => ItemWords(lessons.words);

  /// The words of the course [LessonCatalog] holds now.
  static Future<ItemWords> load() async =>
      ItemWords.of(await LessonCatalog.lessons());

  final Map<String, JpWord> _byItemId = {};

  /// The word whose item id is [itemId], or null for an item that is no word.
  JpWord? byItemId(String itemId) => _byItemId[itemId];
}

/// The English of a word item: its [word]'s gloss, else the text of its card (the same
/// gloss). Null for an item that is no word or has no English.
String? itemMeaning(ItemDef item, {JpWord? word}) {
  if (item.kind != ItemKind.word) return null;
  final fromWord = word?.gloss.trim() ?? '';
  if (fromWord.isNotEmpty) return fromWord;
  for (final ProbeDef p in item.probes) {
    if (p.id == 'card') {
      final text = p.text.trim();
      return text.isEmpty ? null : text;
    }
  }
  return null;
}

/// The kanji form of [word]: its first kanji spelling, or null when it has none.
String? itemKanji(JpWord? word) {
  if (word == null) return null;
  for (final k in word.kanji) {
    if (k.trim().isNotEmpty) return k.trim();
  }
  return null;
}

/// The kana that two or more word items of [items] share. An item id that [items]
/// repeats counts once, so a word that sits in two skills does not share with itself.
Set<String> sameKanaOf(Iterable<ItemDef> items) {
  final ids = <String>{};
  final seen = <String>{};
  final shared = <String>{};
  for (final i in items) {
    if (i.kind != ItemKind.word || i.title.isEmpty) continue;
    if (!ids.add(i.id)) continue;
    if (!seen.add(i.title)) shared.add(i.title);
  }
  return shared;
}

/// [item]'s label in a list whose shared kana are [sameKana] ([sameKanaOf]): its heading,
/// with its English in brackets when another word of the list has its kana.
String itemListLabel(ItemDef item,
    {Set<String> sameKana = const {}, JpWord? word}) {
  final heading = itemHeading(item);
  if (item.kind != ItemKind.word || !sameKana.contains(item.title)) {
    return heading;
  }
  final meaning = itemMeaning(item, word: word);
  return meaning == null ? heading : '$heading ($meaning)';
}
