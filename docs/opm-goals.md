# OPM: Goal Setting → Skill Tree Growing

The object-process model for goals and the skill tree. It sits beside `opm-lesson-extraction.md`,
whose SD5 (Studying) and SD6 (Mastery Judging) feed the item states this model reads.

Status, 2026-12-07: draft from the operator's ruling of 2026-12-07 ("the app proposes a starter
tree"). The OPL sentences are the spec. A diagram file and a sync test follow when a plan builds
this model. Each part is marked **[built]** (in the app on `main`) or **[new]** (needs a plan).

Sources: `docs/learning-and-mastery-pathways.md` ("Goal skills", "Good goals", "Points"), the
target design canvas "HabitCrafts Target Design" (Goals row and the goal-creation row), and
`lib/quiet_room/goals/goal_model.dart`.

Four OPDs:

- **SD-G — Goal Setting**: a big goal is set, its skill tree is proposed and edited, its skills
  grow from study, and each skill completes through "I did it".
- **SD-G1 — Starter Tree Proposing**: the in-zoom of how the app proposes skills, gates and roots
  from the course. **[new]**
- **SD-G2 — Small Goal Setting**: the in-zoom of setting or editing one skill. **[built]**, gate
  picking **[new]**.
- **SD-G3 — Skill Growing and Completing**: the in-zoom of skill status and "I did it". **[built]**,
  grammar roots **[new]**.

## Objects

| Object | States | Holds | Status |
|---|---|---|---|
| **Learner** (agent) | | | built |
| **Big Goal** | draft, active, paused, dropped, complete | wish, why, end state with due date, weekly action, if-then, check-in day | built |
| **Goal Check** | pass, ask, fail (per check C1 to C7) | one result per check | built (C1, C3, C6 need the AI flag) |
| **Course** | | lesson sheets, items, grammar points with their prerequisites | built (items), prerequisites **[new]** |
| **Starter Tree** | proposed, edited, accepted | proposed skills, their gates and roots | **[new]** |
| **Skill** (small goal) | locked, growing, ready, done | can-do, tools (items), gate, roots, end day, milestone day, key phrase, 3 success questions, if-then | built; `gate` exists, never filled |
| **Gate** | open, closed | a skill that must be done, or a grammar root that must leave Learning | skill gate built in the model; grammar gate **[new]** |
| **Grammar Root** | learning, past Learning | one grammar point from the lessons (て形, 〜たら, plain past) | **[new]** (today roots are the 5 core skills) |
| **Item State** | new, learning, waiting, mastered | from SD6 Mastery Judging | built |
| **Self-Assessment** | | 3 answers, help, English, feeling | built |
| **English Trend** | | How much English per completed skill | built (text), chart **[new]** |
| **Points** | | per core skill, in real units | built |

## SD-G — Goal Setting

OPL sentences:

1. **Big Goal Setting** requires **Learner** as its agent and yields **Big Goal** in state *draft*.
   It runs as free text or as the guided path (Wish, Outcome, Obstacle, Plan). **[built]**
2. **Goal Checking** consumes the **Big Goal** draft and yields **Goal Check**. C2, C4, C5 and C7
   are rule checks on the device. C1, C3 and C6 are AI checks and run only when their flag is on.
   A fail or an empty field keeps the goal in *draft*. **[built]**
3. **Big Goal Setting** changes **Big Goal** from *draft* to *active* when no check fails.
   **[built]**
4. **Starter Tree Proposing** consumes the active **Big Goal** and the **Course**, and yields
   **Starter Tree** in state *proposed* (SD-G1). **[new]**
5. **Tree Editing** requires **Learner** and changes **Starter Tree** from *proposed* to *edited*:
   keep, drop, rename or reorder a skill, or add one through Small Goal Setting. **[new]**
6. **Tree Accepting** changes **Starter Tree** to *accepted* and yields one **Skill** per kept
   proposal, each linked to the **Big Goal**. **[new]**
7. **Small Goal Setting** requires **Learner** and yields one **Skill** (SD-G2). It runs from the
   accepted tree's "+ New small goal" at any time. **[built]**
8. **Skill Growing** consumes **Item State** changes and changes each **Skill** between *locked*,
   *growing* and *ready* (SD-G3). **[built]**
9. **Skill Completing** requires **Learner**, consumes a *ready* **Skill**, and yields
   **Self-Assessment**, **Points** and an **English Trend** entry. It changes the **Skill** to
   *done* (SD-G3). **[built]**
10. **Big Goal Completing** requires **Learner** and changes **Big Goal** to *complete* at any
    time. Skills not done stay open, and their items stay in Learning. **[built]**

## SD-G1 — Starter Tree Proposing **[new]**

OPL sentences:

1. **Sheet Matching** consumes **Big Goal** (its end state and wish) and **Course**, and yields up
   to 7 candidate **Skills**, one per lesson sheet or topic that fits the goal. A sheet whose
   every item has left Learning is skipped.
2. **Can-do Drafting** consumes each candidate and yields its can-do ("I can [action] about
   [topic] with [person]"), its key phrase and 3 success questions, from the sheet's own items.
   It runs on the device from templates. No AI call.
3. **Root Finding** consumes the **Course** grammar points of each candidate and yields its
   **Grammar Roots**: the grammar its items need (for example, plain past for "Past-tense
   stories").
4. **Gate Finding** consumes each candidate's **Grammar Roots** and the other candidates, and
   yields its **Gates**:
   - a **grammar gate** when a root is still in Learning ("Opens when plain past leaves
     Learning");
   - a **skill gate** when the candidate builds on another candidate ("Opens when Ask for advice
     is done").
5. **Pace Checking** consumes the candidates and the daily new-item limit and marks a proposal
   that would push open goals past the limit. It never drops a skill on its own.
6. **Starter Tree Proposing** yields **Starter Tree** in state *proposed*: candidates ordered with
   the fewest gates first, at most 7, each showing what it adds ("adds 15 Words, 2 Grammar,
   1 Conversation").

Rules:

- The proposal draws only on the learner's own course. Nothing is invented.
- A gate names its condition, never a price and never a date.
- The learner can drop every proposal and build the tree by hand.

## SD-G2 — Small Goal Setting

OPL sentences:

1. **Recommending** consumes **Course** and yields 2 to 4 recommended skills, each one lesson
   sheet, plus "Write my own". **[built]**
2. **Small Goal Setting** requires **Learner** and yields **Skill** in four steps: choose, tools
   then can-do and end date, milestone and plan, success questions. The why and the check-in are
   borrowed from the **Big Goal**. **[built]** (today in 2 screens)
3. **Gate Picking** requires **Learner** and adds a skill gate or a grammar gate to the **Skill**.
   SD-G1 fills it in for a proposed skill. **[new]**
4. **Goal Checking** runs C2, C4, C5 and C7 on the **Skill**. C4 shows its pace line and warns
   when open goals pass the daily new-item limit. **[built]**

## SD-G3 — Skill Growing and Completing

OPL sentences:

1. **Skill Growing** reads **Item State** for the **Skill**'s tools. **[built]**
   - A **Skill** is *locked* while any **Gate** is closed.
   - It is *growing* while any tool is in Learning. Its bar fills with the share of tools past
     Learning.
   - It is *ready* when no tool is in Learning. Tools waiting for a surprise check do not hold it
     up.
2. **Root Growing** reads **Item State** for each **Grammar Root**. A root past Learning opens
   every grammar gate that names it. **[new]**
3. **Skill Completing** opens from a *ready* **Skill** ("I did it"): the 3 success questions,
   help, English and a feeling, one tap each. **[built]**
4. **Celebrating** yields the celebration: it names the event, quotes the key phrase and the
   feeling, lists the +1 lines, and names the skills it unlocks. **[built]**, "Unlocks" **[new]**
5. **Points Counting** adds a Conversation point on the learner's word, tagged "you said", and
   counts each tool in its core skill on the day it reaches Mastered. **[built]**

## What this needs from the app

| Need | Model change | Where |
|---|---|---|
| Starter Tree object and proposing | yes: a stored proposal, or none if accepted at once | `goal_model.dart`, a new `starter_tree.dart` |
| Grammar prerequisites in the course | yes: a `needs` list on grammar points | `jp_grammar.json` publish, `item_catalog.dart` |
| Grammar gates and grammar roots | yes: `gate` and `roots` accept a grammar point id | `goal_model.dart` (`SmallGoal.gate`, `SmallGoal.roots`) |
| Gate picking in setup | no | `goal_setup_widget.dart` |
| "Unlocks" on the celebration | no | `self_assessment_widget.dart` |

Each model change follows the unknown-value rule: an older build reads a new gate kind as
`unknown` and never throws.
