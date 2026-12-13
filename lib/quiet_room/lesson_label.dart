// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The label of a lesson (onboarding plan 2026-12-11, Task 18, operator ruling A
// 2026-12-13).
//
// A course lesson of 1 or more reads 第N課. The starter course numbers its lessons from
// -19 to 0, so they sort before lesson 1. A starter lesson reads "Starter lesson K", where K
// counts from 1 in sort order: lesson -19 reads "Starter lesson 1" and lesson 0 reads
// "Starter lesson 20". Every lesson label in lib comes from [lessonLabel].

/// The number of starter course lessons, numbered from 1 - [kStarterLessonCount] to 0.
/// test/lesson_label_test.dart checks it against
/// assets/jsons/starter_course/jp_lessons.json.
const int kStarterLessonCount = 20;

/// The label of [lesson]: 第N課 for a course lesson, "Starter lesson K" below 1.
String lessonLabel(int lesson) => lesson >= 1
    ? '第$lesson課'
    : 'Starter lesson ${lesson + kStarterLessonCount}';
