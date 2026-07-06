# In-app AI Tutor + Free-Response Grading

This reference documents how to wire an in-browser AI tutor that calls the
Anthropic API directly from the page, plus the free-response auto-grading
pattern. It is grounded in the canonical implementation at
`~/Desktop/STATS EXAM 2 STUDY GUIDE/stats-tutor/` (`index.html` + `app.js`).

Every generated study app should reproduce this. Two pieces are **load-bearing
contracts** that later code (`upload.js`, `app.js`) depends on:

1. The app exposes a reusable helper **`callAnthropic(prompt)`** → returns the
   assistant's text as a string (async).
2. The Anthropic API key lives **only** in `localStorage` and is sent **only**
   to `api.anthropic.com`.

> Naming note: the canonical app does **not** have a `callAnthropic` helper. It
> inlines the `fetch` inside its `sendTutor(text)` function and reads the key
> with `getKey()`. Going forward, the scaffold **must** extract that fetch into
> a standalone `callAnthropic(prompt)` helper so other modules can reuse it. The
> tutor chat then becomes a thin caller of that helper. The real key getter is
> `getKey()` (returns `localStorage.getItem("<appPrefix>.apiKey")`).

---

## 1. Markup: tutor panel + key modal

Slide-over tutor panel (trimmed from the real `index.html`, lines ~79–99). It is
hidden by default and toggled by adding/removing the `hidden` class:

```html
<!-- AI Tutor slide-over panel -->
<div id="tutorPanel" class="tutor-panel hidden">
  <div class="tutor-head">
    <div>
      <div class="tutor-title">🤖 AI Tutor</div>
      <div class="tutor-sub">Knows your whole course. Ask anything.</div>
    </div>
    <button id="closeTutor" class="x-btn" title="Close">×</button>
  </div>
  <div id="tutorMessages" class="tutor-msgs"></div>
  <div id="tutorChips" class="tutor-chips"></div>
  <form id="tutorForm" class="tutor-form">
    <textarea id="tutorInput" placeholder="Ask anything about the course…" rows="2"></textarea>
    <button type="submit" id="tutorSend">Send</button>
  </form>
  <div class="tutor-foot">
    <button id="resetKey" class="link-btn">Reset API key</button>
    <button id="clearChat" class="link-btn">Clear chat</button>
    <span class="tutor-model">claude-opus-4-8</span>
  </div>
</div>
```

A button somewhere in the UI opens it:

```html
<button id="openTutor" class="tutor-btn">🤖 Ask the AI tutor</button>
```

One-time API-key setup modal (real `index.html`, lines ~101–114). Note it tells
the user exactly where to source the key:

```html
<!-- API key setup modal -->
<div id="keyModal" class="modal hidden">
  <div class="modal-card">
    <h2>One-time setup: Anthropic API key</h2>
    <p>To use the AI tutor, paste your Anthropic API key. It's stored only in
       your browser (localStorage) and sent directly to Anthropic — never to
       anyone else.</p>
    <p>Your key from <code>~/Desktop/Personal Jarvis/.env</code> should work.
       It starts with <code>sk-ant-</code>.</p>
    <input id="keyInput" type="password" placeholder="sk-ant-..." autocomplete="off">
    <div class="modal-actions">
      <button id="saveKey" class="primary">Save key</button>
      <button id="cancelKey" class="ghost">Cancel</button>
    </div>
    <div id="keyError" class="key-error"></div>
  </div>
</div>
```

---

## 2. Key storage

The key is stored in `localStorage` under a per-app prefix (the canonical app
uses `statsTutor.apiKey`; use `<appName>.apiKey` for a generated app). It is
**sourced from `~/Desktop/Personal Jarvis/.env`** — that file holds the
`sk-ant-…` key the user pastes once into the modal.

Getter / saver / reset, from the real `app.js` (lines ~141–174):

```js
function getKey() {
  return localStorage.getItem("statsTutor.apiKey");   // → "<appName>.apiKey"
}

function saveKey() {
  const k = keyInput.value.trim();
  if (!k.startsWith("sk-ant-")) {
    keyError.textContent = "That doesn't look like an Anthropic key (should start with sk-ant-).";
    return;
  }
  localStorage.setItem("statsTutor.apiKey", k);
  keyModal.classList.add("hidden");
  keyError.textContent = "";
  keyInput.value = "";
  if (pendingMessage) {            // resume a send that was blocked on the key
    const m = pendingMessage; pendingMessage = null;
    sendTutor(m);
  }
}

// "Reset API key" button: clears the stored key; user is re-prompted next ask.
document.getElementById("resetKey").addEventListener("click", () => {
  localStorage.removeItem("statsTutor.apiKey");
  alert("API key cleared. You'll be prompted again next time you ask the tutor a question.");
});
```

Validation rule: the key **must** start with `sk-ant-`, else show an inline
error. The modal is opened lazily — only when the user actually asks something
and no key is stored yet (see `sendTutor` below). The pending message is stashed
so the send resumes after the key is saved.

---

## 3. The browser fetch to Anthropic

The request hits `https://api.anthropic.com/v1/messages`. The
**`anthropic-dangerous-direct-browser-access: true`** header is what makes a
direct browser call work (it disables the CORS preflight rejection). Model is
`claude-opus-4-8`.

Real request shape, from `app.js` (lines ~293–307):

```js
const res = await fetch("https://api.anthropic.com/v1/messages", {
  method: "POST",
  headers: {
    "Content-Type": "application/json",
    "x-api-key": key,
    "anthropic-version": "2023-06-01",
    "anthropic-dangerous-direct-browser-access": "true",
  },
  body: JSON.stringify({
    model: "claude-opus-4-8",
    max_tokens: 1024,
    system: TUTOR_SYSTEM,        // course-context system prompt (see §5)
    messages: apiMessages,       // [{role:"user"|"assistant", content:"…"}, …]
  }),
});

const data = await res.json();
const text = data.content?.[0]?.text || "(no response)";
```

Errors: if `!res.ok`, parse `JSON.parse(errText).error?.message` for a friendly
message and tell the user to "Reset API key" on an `invalid x-api-key`. Wrap the
whole thing in try/catch for network errors.

### The `callAnthropic(prompt)` contract (scaffold-imposed)

The scaffold extracts the fetch above into a single reusable helper. **All
modules (`app.js`, `upload.js`, grading) call this — never duplicate the fetch.**

```js
/**
 * callAnthropic(prompt, opts?) → Promise<string>
 *   prompt : a single user-turn string (the common case), OR
 *   opts   : { system, messages, maxTokens } for multi-turn / custom system.
 * Returns the assistant's text. Throws on missing key / API / network error.
 */
async function callAnthropic(prompt, opts = {}) {
  const key = getKey();
  if (!key) throw new Error("NO_API_KEY");   // caller opens the key modal

  const body = {
    model: "claude-opus-4-8",
    max_tokens: opts.maxTokens ?? 1024,
    system: opts.system ?? COURSE_SYSTEM,
    messages: opts.messages ?? [{ role: "user", content: prompt }],
  };

  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-api-key": key,
      "anthropic-version": "2023-06-01",
      "anthropic-dangerous-direct-browser-access": "true",
    },
    body: JSON.stringify(body),
  });

  if (!res.ok) {
    const errText = await res.text();
    let msg; try { msg = JSON.parse(errText).error?.message || errText; } catch { msg = errText; }
    throw new Error(msg);
  }
  const data = await res.json();
  return data.content?.[0]?.text || "";
}
```

The tutor chat handler becomes a thin wrapper that maintains conversation state
and calls `callAnthropic(text, { messages: apiMessages, system: COURSE_SYSTEM })`.
The key-gating flow (stash pending message, open modal, resume on save) stays in
the chat handler, exactly as in the canonical `sendTutor`:

```js
async function sendTutor(text) {
  if (!getKey()) {                 // lazy key prompt
    pendingMessage = text;
    keyModal.classList.remove("hidden");
    return;
  }
  pushUser(text);
  const loadingIdx = pushAssistant("", true);
  const apiMessages = conversation.slice(0, -1).map(m => ({ role: m.role, content: m.content }));
  try {
    const reply = await callAnthropic(text, { messages: apiMessages });
    updateAssistant(loadingIdx, reply, false);
  } catch (err) {
    updateAssistant(loadingIdx, `⚠️ ${err.message}`, false);
  }
}
```

---

## 4. Free-response grading pattern

For short-answer / free-response questions the app sends the question, the
answer key (or rubric), and the student's answer, and asks the model to return
**strict JSON** that the app parses. Use `callAnthropic` with a dedicated
grading system prompt and ask for JSON only.

Grading prompt template:

```js
function gradeFreeResponse(question, answerKey, studentAnswer) {
  const prompt =
`You are grading one free-response exam answer. Compare the student's answer to
the answer key / rubric and grade it.

QUESTION:
${question}

ANSWER KEY / RUBRIC:
${answerKey}

STUDENT ANSWER:
${studentAnswer}

Return ONLY a JSON object, no prose, no markdown fences, in exactly this shape:
{"score": <integer 0-100>, "correct": <true|false>, "feedback": "<2-3 sentences: what was right, what was missing or wrong, and the one thing to fix>"}

Grade on substance, not wording. "correct" is true if score >= 70. Be fair but
hold the standard of the answer key.`;

  return callAnthropic(prompt, {
    system: "You are a strict, fair exam grader. You output only valid JSON.",
    maxTokens: 512,
  });
}
```

Parsing the result (be defensive — strip any stray fences before `JSON.parse`):

```js
const raw = await gradeFreeResponse(q, key, answer);
const clean = raw.replace(/```json|```/g, "").trim();
let result;
try {
  result = JSON.parse(clean);          // {score, correct, feedback}
} catch {
  result = { score: 0, correct: false, feedback: "Could not parse the grade — try again." };
}
// result.score (0–100), result.correct (bool), result.feedback (string)
```

---

## 5. System-prompt pattern (course context injection)

The system prompt is one big string constant (`TUTOR_SYSTEM` in the canonical
app, lines ~179–202) that frames the model as **"a tutor who knows this entire
course."** Course material is injected directly into that string: the real app
hard-codes the full Comm 87 topic outline (every test, formula, decision tree)
into `TUTOR_SYSTEM`.

For a generated app, build the system prompt from the ingested course materials
(notes, syllabus, study guide text) so the tutor genuinely "knows the course":

```js
const COURSE_SYSTEM = `You are a patient, sharp tutor helping ${USER_NAME} prepare
for the ${COURSE_NAME} exam. You know this entire course. Be encouraging but not
patronizing — skip filler, get to the answer, explain like the student is smart
but treat the material as if it may be new.

============ COURSE MATERIAL ============
${COURSE_NOTES}   // the ingested/summarized notes, topics, formulas, decision rules

STYLE: Keep answers concise unless asked for a deep walkthrough. Plain English
first, formulas second. When quizzing, one question at a time with immediate
feedback. Don't invent material outside the course above. Gently redirect
off-topic questions back to exam prep.`;
```

Shape mirrors the real `TUTOR_SYSTEM`: persona → injected course outline →
style/guardrails. Same `COURSE_SYSTEM` is passed as the `system` param for both
tutor chat and (optionally) grading, though grading uses its own strict-JSON
system string.

Seed the chat with a welcome message and a few suggested-question chips
(`SUGGESTED_QUESTIONS` / `renderChips()` in the canonical app) so the panel isn't
empty on first open.

---

## 6. Security note

- The Anthropic API key lives **only** in the browser's `localStorage`
  (`<appName>.apiKey`). It is never written to disk by the app, never bundled,
  never committed.
- The key is sent **only** to `https://api.anthropic.com` via the `x-api-key`
  header — never to any third-party server. The app is fully offline/static
  except for this one direct-to-Anthropic call.
- The "Reset API key" button clears it from `localStorage` on demand.
- The modal copy states this explicitly so the user understands where the key
  goes before pasting it.
