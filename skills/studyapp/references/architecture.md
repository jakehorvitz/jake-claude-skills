# Study App Architecture

This documents the proven architecture of the canonical "Stats FINAL Tutor" app
(`~/Desktop/STATS EXAM 2 STUDY GUIDE/stats-tutor/`). Reproduce these patterns when
building a new study app. All excerpts below are taken verbatim from the real app.

The whole thing is a static, offline, single-page app: plain HTML + CSS + vanilla
JS. No framework, no bundler, no server. Open `index.html` (or serve the folder)
and it runs. The only network call is the optional AI tutor talking directly to
the Anthropic API from the browser.

---

## 1. No build step

There is no build, no `package.json`, no transpile. Files are loaded with plain
`<script>` tags at the bottom of `index.html`, **in dependency order**. Order
matters because modules reference globals defined by earlier files, and `app.js`
(the router + wiring) must load LAST so every `CONTENT` page and the engines
already exist when it first renders.

The actual include block from `index.html`:

```html
<script src="track.js?v=1"></script>        <!-- track/state: getTrack/setTrack, TRACK_TOPICS -->
<script src="content.js?v=9"></script>      <!-- content modules: register CONTENT[...] -->
<script src="content_s3.js?v=2"></script>
<script src="crittables.js?v=1"></script>
<script src="spss.js?v=1"></script>
<script src="homework.js?v=9"></script>
<script src="mock.js?v=10"></script>        <!-- engines: MockExam object -->
<script src="mock_s3.js?v=1"></script>
<script src="studyguide.js?v=9"></script>
<script src="app.js?v=10"></script>         <!-- router + wiring, LAST -->
```

Load order rule of thumb: **track/state → content modules → engines → app.js**.

The `?v=N` query strings are manual cache-busters — bump them when you change a
file (the `<head>` also sets no-cache meta tags). There is no automatic hashing.

---

## 2. Content-module contract

There is a single global object, `CONTENT`, declared in the first content module.
Every page is a key on `CONTENT` whose value is a **function returning an HTML
string**. From the top of `content.js`:

```js
// All lesson content for Stats Exam 2 tutor.
// Each entry is a function returning the HTML string for that page.
const CONTENT = {
  plan: () => `
    <h1>Your 4-Day Plan</h1>
    <p class="lede">...</p>
  `,
  // ... more pages
};
```

Additional content files (e.g. `content_s3.js`, `homework.js`) **add** their pages
to the same object created in `content.js`, like `CONTENT.s3home = () => \`...\`;`.
Because `content.js` declares `const CONTENT = {...}` first, every later module
just assigns new keys onto it.

`render(pageId)` injects the page by calling its function and writing the string
into the `#page` element. The minimal core of `render()`:

```js
const pageEl = document.getElementById("page");
function render(pageId) {
  pageEl.innerHTML = CONTENT[pageId]();
  // ...active-link toggle + post-render wiring (below)...
}
```

### Minimal copy-ready "hello world" content module

```js
// hello.js — include AFTER content.js (which declares `const CONTENT`)
CONTENT["hello"] = () => `
  <h1>Hello, studyapp</h1>
  <p class="lede">This page is just an HTML string returned by a function.</p>
  <button data-done="hello">Mark this topic done</button>
  <button class="ask-tutor" data-prompt="Explain this topic simply.">Ask the tutor</button>
`;
```

To make it reachable, add a nav link `<a class="nav-link" data-page="hello">Hello</a>`
and include `hello.js` in `index.html` (after `content.js`, before `app.js`).

---

## 3. Hash router

The router is `location.hash` ↔ `render()`. There is no history API, no path
routing — just the URL fragment. `navigate(pageId)` sets the hash; a `hashchange`
listener re-renders; the default page is used when the hash is empty or unknown.
Verbatim from `app.js`:

```js
function navigate(pageId) {
  location.hash = "#" + pageId;
}

window.addEventListener("hashchange", () => {
  render((location.hash || "#plan").slice(1));
});
```

And `render()` guards against unknown ids by falling back to a home page:

```js
function render(pageId) {
  if (!CONTENT[pageId]) pageId = (typeof getTrack === "function" && getTrack() === "s3") ? "s3home" : "plan";
  // ... any router navigation also cancels a running exam timer (see §7)
  pageEl.innerHTML = CONTENT[pageId]();
  // ...
}
```

In-page links use `data-link="pageId"` and are wired (in `render()`) to call
`navigate()` on click, so content authors never touch the hash directly.

---

## 4. Sidebar nav

Nav links are plain anchors carrying the target page in `data-page`:

```html
<a class="nav-link" data-page="ttest">1️⃣ t-tests</a>
```

They are collected once and wired to `navigate()`, and `render()` toggles the
`active` class on the matching link each time it runs:

```js
const navLinks = document.querySelectorAll(".nav-link");
navLinks.forEach(a => a.addEventListener("click", () => navigate(a.dataset.page)));

// inside render(pageId), after injecting the HTML:
navLinks.forEach(a => a.classList.toggle("active", a.dataset.page === pageId));
```

(The canonical app also has a Section 2 / Section 3 "track" toggle that
show/hides nav links by a `track-s2` / `track-s3` / `track-both` class — that's an
app-specific feature, not part of the base architecture.)

---

## 5. Wiring after render

Because pages are raw HTML strings, any interactivity is wired up **after**
`innerHTML` is set, by querying inside `#page`. `render()` runs these hooks every
time it renders a page:

- **Quizzes** — every `.quiz` element is passed to `wireQuiz`:
  ```js
  pageEl.querySelectorAll(".quiz").forEach(wireQuiz);
  ```
  `wireQuiz` adds click handlers to each `.quiz-opt`; on click it marks the picked
  option, reveals the correct one (`data-correct="true"`), and shows the
  `.quiz-explain` block.

- **Mark-done buttons** — any element with a `data-done="topicId"` attribute:
  ```js
  pageEl.querySelectorAll("[data-done]").forEach(btn => {
    const topic = btn.dataset.done;
    if (progress[topic]) { btn.classList.add("marked"); btn.textContent = "✓ Done — marked"; }
    btn.addEventListener("click", () => {
      progress[topic] = !progress[topic];
      saveProgress();
      updateProgressUI();
      // toggle class + label
    });
  });
  ```

- **Ask-tutor pre-prompts** — `.ask-tutor` buttons open the tutor panel and
  optionally pre-fill the input from `data-prompt`:
  ```js
  pageEl.querySelectorAll(".ask-tutor").forEach(btn => {
    btn.addEventListener("click", () => {
      openTutor();
      const p = btn.dataset.prompt;
      if (p) { tutorInput.value = p; tutorInput.focus(); }
    });
  });
  ```

- **In-page nav links** — `[data-link]` elements call `navigate(...)` (see §3).

---

## 6. localStorage

All state is namespaced strings in `localStorage`. The canonical app uses the
`statsTutor.*` prefix — pick your own app prefix and reuse this shape:

- **Progress** — a plain object of `{ topicId: true }`, loaded on startup and
  saved on every change:
  ```js
  let progress = {};
  try { progress = JSON.parse(localStorage.getItem("statsTutor.progress") || "{}"); } catch (e) {}
  function saveProgress() { localStorage.setItem("statsTutor.progress", JSON.stringify(progress)); }
  ```

- **API key** — the user's Anthropic key, stored locally and only ever sent to
  Anthropic:
  ```js
  function getKey() { return localStorage.getItem("statsTutor.apiKey"); }
  // saved by saveKey() after validating it starts with "sk-ant-"
  ```

- **Track / state** — defined in `track.js` (loaded first), so all modules can
  read the active track:
  ```js
  function getTrack() { const t = localStorage.getItem("statsTutor.track"); /* default */ }
  function setTrack(t) { localStorage.setItem("statsTutor.track", t); }
  ```

---

## 7. Mock exam engine

The timed-exam engine is a single global object literal named **`MockExam`** (in
`mock.js`). Note the real name — it is literally `MockExam`, not a class. Key
methods: `start(config)`, `startTimer()`, `stopTimer()`, `renderRunner()`,
`renderResults()`.

`start()` builds the question plan, stores everything on `MockExam.state`
(including `endTime` and `durationMin`), then kicks off the timer and renders:

```js
const MockExam = {
  state: null,
  start(config) {
    // ...build plan, set this.state = { ..., endTime: timed ? Date.now() + durationMin*60*1000 : null }
    if (timed) this.startTimer();
    this.renderRunner();
  },
  startTimer() {
    this.stopTimer();
    this._examTimer = setInterval(() => {
      const s = this.state;
      if (!s) { this.stopTimer(); return; }
      const remain = s.endTime - Date.now();
      if (remain <= 0) {            // auto-submit at zero
        this.stopTimer();
        s.timedOut = true;
        this.renderResults();
        return;
      }
      // update #mockTimer text "m:ss", add warn/danger classes near the end
    }, 250);
  },
  stopTimer() {
    if (this._examTimer) { clearInterval(this._examTimer); this._examTimer = null; }
  },
};
```

The countdown is real: it's a `setInterval` (250ms) computing `endTime - Date.now()`,
updates the `#mockTimer` element, and when `remain <= 0` it stops the timer, sets
`timedOut`, and calls `renderResults()` — i.e. it **auto-submits at 0:00**.

**Router ↔ timer integration:** because navigating away from a running exam should
kill its clock, `render()` cancels any running timer up front:

```js
// in render(), before injecting the new page:
if (typeof MockExam !== "undefined" && typeof MockExam.stopTimer === "function") {
  MockExam.stopTimer();
}
```

(The canonical app also has a Section-3 variant in `mock_s3.js` and a combined
"full final" mode via `start({ mode: 'combined' })`, but the engine shape above is
the reusable core.)

---

## 8. How to build a new app from this

1. **Copy the scaffold** — `index.html`, `styles.css`, `track.js` (or a smaller
   state file), and an empty `content.js` that declares `const CONTENT = {};`.
2. **Add content modules** — one file per content area, each registering pages:
   `CONTENT["pageId"] = () => \`<html string>\`;`. Reuse the `.quiz`,
   `[data-done]`, `.ask-tutor`, and `[data-link]` conventions so the existing
   wiring picks them up for free.
3. **Register pages** by giving each a unique key on `CONTENT`.
4. **Add nav links** — `<a class="nav-link" data-page="pageId">Label</a>` in the
   sidebar.
5. **Include scripts in order** in `index.html`: track/state → content modules →
   engines (e.g. `mock.js`) → `app.js` LAST. Bump the `?v=N` cache-buster when you
   edit a file.
6. **Keep `app.js` as-is** — the router, `render()` hooks, progress, localStorage
   helpers, and tutor wiring are generic and rarely need to change.
