# Mode Catalog

The set of study modes a generated app can include. Read this during **Phase 2**
(detect subject → select modes). Every app ships the **4 standard modes**, then adds
**course-specific modes** auto-picked from the catalog below by subject — with freedom
to **invent** a new mode when nothing fits.

## The CONTENT contract (how every mode plugs in)

Every mode is one or more pages registered on the global `CONTENT` map. A page is a
function returning an HTML string for that view. The router (`app.js`) renders
`CONTENT[pageId]()` into the main pane; links use `data-link="<pageId>"`.

```js
// in some content module, loaded via <script> in index.html
CONTENT.mock      = () => `<h1>Mock Exam</h1> ... `;   // a page
CONTENT.critdrill = () => { setTimeout(initDrill, 0); return `<div>Loading…</div>`; };
```

Rules that hold for **all** modes:
- **One page id per mode/view.** A mode may register several ids (e.g. `mock`, a results
  view, `review`). Topic practice registers one page per topic OR one page + a topic param.
- **Question/lesson data is plain JS** declared in the same module (`const X_BANK = [...]`),
  mined from materials first, AI-filled to volume.
- **Progress and missed items live in `localStorage`** under a namespaced key,
  e.g. `"<appKey>.missed"`, `"<appKey>.mockResults"`, `"<appKey>.critDrill"`. Read on render,
  write on answer. No backend.
- Self-check published reference values on load (assert known anchors) so a transcription
  typo can't silently ship — mirrors `runCritSelfCheck()` in the stats app.

---

## 1. Standard modes — ALWAYS included

### 1a. Timed mock exams
**Purpose:** full-length, exam-realistic run. A real countdown timer, **auto-submit at 0:00**,
graded at the end with a score and a per-topic breakdown. The single most important mode.

**CONTENT pages:** `mock` (the running exam + timer) and a results/score view (can be the
same id re-rendered in a "done" state, or a separate `mockResults`). Missed questions are
written to the shared missed-items store for the review mode (1d) to replay.

**Question shape** (supports plain MC, fill-in-the-blank AI-graded, and shared-scenario chains):
```json
{
  "type": "mc",
  "topic": "ttest",
  "prompt": "A researcher compares two independent groups on a continuous DV. Which test?",
  "options": ["Independent-samples t-test", "Paired t-test", "Chi-square", "One-way ANOVA"],
  "correct": 0,
  "explain": "Two groups, continuous DV, between-subjects → independent-samples t-test."
}
```
```json
{ "type": "fitb", "topic": "anova", "prompt": "State H1 for a directional one-way ANOVA…",
  "rubric": "Full credit mentions group means differ in the stated direction…" }
```
```json
{ "type": "chain", "scenario": "A 2x2 design on job satisfaction…",
  "subs": [ { "type": "mc", "prompt": "How many main effects?", "options": ["1","2","3"], "correct": 1 },
            { "type": "fitb", "prompt": "Interpret the interaction.", "rubric": "…" } ] }
```
Timer config + a floor per topic (e.g. ≥5 slots/topic; a chain counts as N slots).
Result object stored: `{ score, total, perTopic: {ttest: {right, total}}, missed: [qId,…], ts }`.

### 1b. Rapid drills
**Purpose:** quick-fire flashcard / speed drills, **one item at a time**, immediate
right/wrong, tracking **streak and accuracy**. For fast recall reps, not exam realism.

**CONTENT pages:** `drill` (single-card UI; advances on answer). Optional per-deck variants.

**Item shape:**
```json
{ "front": "Type I error", "back": "Rejecting H0 when it is actually true (false positive)",
  "topic": "inference" }
```
**localStorage:** `"<appKey>.drill"` → `{ streak, best, seen, right, perDeck: {…} }`.
Missed cards push to the shared missed store.

### 1c. Topic practice
**Purpose:** **untimed**, grouped by topic/chapter — grind weak areas at your own pace
with answers revealable per question. No clock, no overall score pressure.

**CONTENT pages:** one page per topic (`practice_ttest`, `practice_anova`, …) OR a single
`practice` page that takes the active topic from a selector / link param. Reuse the same
question objects as the mock bank, filtered by `topic`.

**Item shape:** same as the mock MC/fitb objects (1a), just rendered untimed with a
"Show answer / explanation" toggle. Tracks attempted/correct per topic in
`"<appKey>.practice"`; missed items feed the review store.

### 1d. Explanations + mistake review
**Purpose:** two halves. (1) After **every** answer in any mode, show the worked
solution / explanation inline. (2) A **"Review your mistakes"** view that **replays missed
questions** read from the shared missed-items localStorage store.

**CONTENT pages:** `review` (renders the missed queue as a re-practice session; correct on
re-attempt removes the item from the store). Inline explanations are not a separate page —
they render from each question's `explain`/`rubric` field wherever it's answered.

**Missed-items store (shared contract, written by 1a/1b/1c, read by 1d):**
```json
// localStorage key: "<appKey>.missed"
[ { "qId": "ttest-014", "mode": "mock", "topic": "ttest",
    "prompt": "…", "yourAnswer": 2, "correct": 0, "explain": "…", "ts": 1717200000000 } ]
```
`review` iterates this array; a correct re-answer splices the entry out (so the queue
shrinks as you fix mistakes).

---

## 2. Course-specific catalog (pick what fits the subject)

Add the ones that match the detected subject. All follow the CONTENT contract above.

### 2a. Image-ID / slide recognition
**When:** the exam shows an image and you name the work/artist/term/structure.
**Subjects:** art history, architecture, biology (micrographs), geology (rock/mineral ID),
med/anatomy (radiographs), music (score excerpts).
**CONTENT pages:** `imageid` (shows image → MC or free-text guess → reveal). Images come from
`_work/jpg/` indexed by `photos_*.json`.
**Item shape:**
```json
{ "img": "jpg/slide_042.jpg", "answer": "The Arnolfini Portrait",
  "artist": "Jan van Eyck", "year": "1434",
  "options": ["The Arnolfini Portrait","Las Meninas","The Night Watch","Girl with a Pearl Earring"],
  "tags": ["Northern Renaissance"] }
```

### 2b. Vocab / term-matching
**When:** heavy terminology; term ↔ definition recall.
**Subjects:** almost everything (languages, bio, law, humanities, history).
**CONTENT pages:** `vocab` (match / flip / type-the-term). Can power both a matching grid
and a flashcard run.
**Item shape:**
```json
{ "term": "Chiaroscuro", "def": "Strong contrast between light and dark to model form",
  "topic": "techniques", "aliases": ["chiaroscuro"] }
```
**localStorage:** `"<appKey>.vocab"` → per-term mastery (e.g. Leitner box / seen / right).

### 2c. Formula / critical-value lookup drill
**When:** timed lookup against reference tables or formula recall — the stats app's
`critdrill`. The skill is reading the right value off the right table under time.
**Subjects:** stats, math, physics, chem (constants/conversions), finance.
**CONTENT pages:** `critdrill` (timed prompt → enter value → check against table) plus a
`tables` reference page showing the clean tables. Tables are plain JS objects keyed by the
lookup dimension; **assert anchor values on load**.
**Reference + item shape:**
```json
// table (e.g. t distribution), keyed by df: [1-tail .05, 1-tail .01, 2-tail .05, 2-tail .01]
{ "10": [1.812, 2.764, 2.228, 3.169], "20": [1.725, 2.528, 2.086, 2.845] }
```
```json
{ "ask": "two-tailed t critical, df=20, α=.05", "table": "t", "key": 20, "col": 2,
  "answer": 2.086, "tolerance": 0.001 }
```
**localStorage:** `"<appKey>.critDrill"` → per-drill-type accuracy + median speed.

### 2d. Decision-tree / "which concept/test applies"
**When:** the exam is mostly "given this scenario, pick the right method/test/concept."
**Subjects:** stats (which test), math (which technique), CS (which algorithm/data structure),
medicine (which diagnosis path), law (which doctrine).
**CONTENT pages:** `decision` (scenario → choose method, then reveal the reasoning path).
**Item shape:**
```json
{ "scenario": "Continuous DV, 1 IV with 3 levels, between-subjects.",
  "options": ["t-test","one-way ANOVA","two-way ANOVA","chi-square"],
  "correct": 1,
  "reasoning": "3 levels of one factor → one-way ANOVA, not a t-test (>2 groups)." }
```

### 2e. Diagram / map labeling
**When:** label parts of a diagram, structure, or map.
**Subjects:** anatomy, biology (cell/organ diagrams), geography, geology, EE/circuits.
**CONTENT pages:** `label` (image with numbered hotspots → name each; or drag-label).
**Item shape:**
```json
{ "img": "jpg/heart.jpg",
  "parts": [ { "id": 1, "x": 0.42, "y": 0.30, "answer": "Aorta", "aliases": ["the aorta"] },
             { "id": 2, "x": 0.55, "y": 0.61, "answer": "Left ventricle" } ] }
```
`x`/`y` are fractional coordinates so it scales with image size. Tracks per-part accuracy.

### 2f. Essay / free-response outline builder
**When:** essay or free-response exams; practice building a thesis + structured outline.
**Subjects:** humanities, history, English, poli-sci, philosophy, law.
**CONTENT pages:** `essay` (prompt → user writes thesis + outline → **AI-graded** against a
rubric via the in-app tutor, browser→Anthropic `claude-opus-4-8`).
**Item shape:**
```json
{ "prompt": "Assess the causes of the 1789 French Revolution.",
  "rubric": "Strong answers name fiscal crisis, Enlightenment ideas, social/estate structure; take a clear position; structure 3+ supported points.",
  "model_outline": ["Thesis: structural fiscal collapse + ideological shift…","Point 1: debt & taxation…"] }
```
**localStorage:** `"<appKey>.essay"` → saved drafts + last AI score/feedback per prompt.

---

## 3. Subject → recommended modes

Standard 4 are implied for every row; this table lists the **course-specific** adds.

| Subject | Recommended course-specific modes |
|---|---|
| Art history / architecture | Image-ID + Vocab |
| Stats / math / physics / chem | Formula/critical-value drill + Decision-tree |
| Biology / anatomy | Diagram labeling + Image-ID + Vocab |
| Humanities / essay-based exams (English, philosophy, poli-sci) | Essay outline builder + Vocab |
| Language / heavy memorization | Vocab match + Rapid drills (emphasized) |
| History | Vocab + Decision-tree (timeline / "which era/cause" style) |
| Computer science | Decision-tree (which algorithm/structure) + Vocab |
| Law | Decision-tree (which doctrine) + Essay outline builder + Vocab |
| Geography / geology | Diagram/map labeling + Image-ID + Vocab |
| Finance / econ | Formula drill + Decision-tree + Vocab |

When a subject spans rows (e.g. a bio course that's half image-ID, half essay), combine the
relevant adds — there is no cap on course-specific modes; pick what the materials demand and
confirm the set with Jake before building.

---

## 4. Invent a mode if nothing fits

If no catalog mode matches how the class is actually tested, **invent a new mode**. Do not
force the material into an ill-fitting catalog mode. A new mode is legitimate as long as it
follows the same **CONTENT-module contract**:

1. **Pick a page id** (e.g. `CONTENT.proofbuilder`, `CONTENT.sightreading`,
   `CONTENT.codetrace`).
2. **Render an HTML view** from that function, wired into the router and nav like any other
   mode; link to it with `data-link="<id>"`.
3. **Declare its data as plain JS** in the module, mined from materials first then AI-filled.
4. **Persist progress + missed items in namespaced `localStorage`**
   (`"<appKey>.<mode>"`), and push misses to the shared `"<appKey>.missed"` store so the
   standard **Explanations + mistake review** mode replays them too.
5. **Show a worked explanation after each answer**, same as every other mode.

Examples worth inventing when the subject calls for it: proof / derivation step-ordering,
musical sight-reading or interval ID, code-tracing ("what does this output"), case-law
issue-spotting, clinical-vignette diagnosis, language listening/dictation. Name it for what
it trains, keep it inside the contract, and it slots in cleanly alongside the standard 4.
