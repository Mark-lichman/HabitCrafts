# Glossary

The domain terms of HabitCrafts Japanese study. The rules live in
`docs/learning-and-mastery-pathways.md`. The lesson and tree screens are in
`docs/design/lessons-and-learning-tree.md`. Code owns every rule number, so this glossary names
constants, never their values.

| Term | Meaning |
| --- | --- |
| Big tree | The subject tree: the goals as branches and the fixed core skills. The Goals tab draws it under the title `kNorthStarTitle`. A tap on a goal opens its Little tree. |
| Blossom | The tree stage of a Mastered item. |
| Bud | The tree stage of an item that left Learning and waits for its surprise checks. |
| Daily practice | The day's mix of new items, practice on items in Learning, and surprise checks. It is the Mastery path. Its old name was "daily lesson", which this glossary keeps only as history. |
| First run | A learner's first pass through a lesson. Its answers earn Learning ticks. It ends when the last answerable try is answered, and a `lesson_done` side event records it. |
| Leaf | The tree stage of an item in Learning. The item has one leaf per format. |
| Lean contract | The small record shape the extraction model returns for a sheet: items, examples, patterns and tables. Code builds tiles, hiragana, romaji and choices from it. |
| Learning tree | The tree that shows each item's stage, each lesson's fill and each sheet's branch. It grows with every answer. |
| Lesson | A cut of one sheet's items in sheet order, aimed at the lesson time target (`kLessonTargetMinutes`). It feeds Learning, never Mastery. |
| Little tree | One goal's tree: its skills as branches, with each skill's lessons inside it. Home's Little tree card shows the course's items by stage, and its See your Little tree opens the main goal's Little tree. A lesson or practice session has a live Little tree panel, with its Newest gains and the session's items. The panel sits beside the session on a wide screen, and the Little tree button opens it on a phone. How your tree grows covers both trees. |
| Petal | One surprise check the item passed after it left Learning. |
| Picture fallback | The text try used when an item has no picture: the new card shows the word large, and hear and pick shows English choices. |
| Plant | A new item from a lesson the learner started. Today's practice card reads "M to plant" with its plain word, new items, beside it. |
| Repeat | Any run of a lesson after its first run. It changes no tick and no check. |
| Seed | The tree stage of an item the learner has not met. |
| Tick | One right answer without help in one format, counted at most once a day. `kFormatCreditsNeeded` sets how many each format needs. |
| Water | A review of something the learner knows: a practice card or a surprise check in the daily practice. Today's practice card reads "N to water" with its plain word, reviews, beside it. |
