// ============================================================
//  app.js — router + tutor wiring (load LAST, after upload.js
//  and any generated content modules). See references/architecture.md.
// ============================================================

// CONTENT is initialized in an inline <script> in index.html BEFORE upload.js
// runs (upload.js assigns CONTENT["upload"] at load time). We just reference it.
const CONTENT = window.CONTENT;

// ============================================================
//  Router + page rendering
// ============================================================
const pageEl = document.getElementById("page");
const navLinks = document.querySelectorAll(".nav-link");

function render(pageId) {
  // Fall back to a default page for unknown/empty ids.
  // TODO(studyapp): set the default landing page id (e.g. "home").
  if (!CONTENT[pageId]) pageId = "upload";

  // Any router navigation cancels a running exam timer, if a MockExam engine
  // is present (in-exam "Next" re-renders directly, not through the router).
  if (typeof MockExam !== "undefined" && typeof MockExam.stopTimer === "function") {
    MockExam.stopTimer();
  }

  pageEl.innerHTML = CONTENT[pageId]();

  // Mark active nav link.
  navLinks.forEach(a => a.classList.toggle("active", a.dataset.page === pageId));

  // Generic post-render wiring (each guarded by typeof so a generated app only
  // pays for the hooks whose modules it actually included).

  // Quizzes — wire every .quiz element if a wireQuiz engine is present.
  if (typeof wireQuiz === "function") {
    pageEl.querySelectorAll(".quiz").forEach(wireQuiz);
  }

  // Mark-done buttons.
  pageEl.querySelectorAll("[data-done]").forEach(btn => {
    const topic = btn.dataset.done;
    if (progress[topic]) { btn.classList.add("marked"); btn.textContent = "✓ Done — marked"; }
    btn.addEventListener("click", () => {
      progress[topic] = !progress[topic];
      saveProgress();
      btn.classList.toggle("marked", progress[topic]);
      btn.textContent = progress[topic] ? "✓ Done — marked" : "Mark this topic done";
    });
  });

  // Ask-tutor pre-prompts.
  pageEl.querySelectorAll(".ask-tutor").forEach(btn => {
    btn.addEventListener("click", () => {
      openTutor();
      const p = btn.dataset.prompt;
      if (p) { tutorInput.value = p; tutorInput.focus(); }
    });
  });

  // In-page nav links.
  pageEl.querySelectorAll("[data-link]").forEach(a => {
    a.style.cursor = "pointer";
    a.addEventListener("click", (e) => { e.preventDefault(); navigate(a.dataset.link); });
  });

  // Upload page: attach dropzone + uploaded-sources list (defined in upload.js).
  if (pageId === "upload" && typeof wireUpload === "function") {
    wireUpload();
  }

  // Scroll main back to top.
  const main = document.getElementById("main");
  if (main) main.scrollTop = 0;
}

function navigate(pageId) {
  location.hash = "#" + pageId;
}

window.addEventListener("hashchange", () => {
  render((location.hash || "#upload").slice(1));   // TODO(studyapp): default page id
});

navLinks.forEach(a => a.addEventListener("click", () => navigate(a.dataset.page)));

// ============================================================
//  Progress tracking (localStorage: studyApp.progress)
// ============================================================
let progress = {};
try { progress = JSON.parse(localStorage.getItem("studyApp.progress") || "{}"); } catch (e) {}
function saveProgress() { localStorage.setItem("studyApp.progress", JSON.stringify(progress)); }

// ============================================================
//  AI Tutor — Anthropic Messages API direct from the browser
// ============================================================
const tutorPanel = document.getElementById("tutorPanel");
const tutorMsgs = document.getElementById("tutorMessages");
const tutorForm = document.getElementById("tutorForm");
const tutorInput = document.getElementById("tutorInput");
const tutorSend = document.getElementById("tutorSend");
const tutorChips = document.getElementById("tutorChips");
const keyModal = document.getElementById("keyModal");
const keyInput = document.getElementById("keyInput");
const keyError = document.getElementById("keyError");

document.getElementById("openTutor").addEventListener("click", openTutor);
document.getElementById("closeTutor").addEventListener("click", () => tutorPanel.classList.add("hidden"));
document.getElementById("saveKey").addEventListener("click", saveKey);
document.getElementById("cancelKey").addEventListener("click", () => keyModal.classList.add("hidden"));
document.getElementById("resetKey").addEventListener("click", () => {
  localStorage.removeItem("studyApp.apiKey");
  alert("API key cleared. You'll be prompted again next time you ask the tutor a question.");
});
document.getElementById("clearChat").addEventListener("click", () => {
  conversation = [];
  renderMessages();
});

keyInput.addEventListener("keydown", (e) => {
  if (e.key === "Enter") { e.preventDefault(); saveKey(); }
});

function openTutor() {
  tutorPanel.classList.remove("hidden");
  if (conversation.length === 0) seedWelcome();
  setTimeout(() => tutorInput.focus(), 100);
}

// ----- API key storage (localStorage: studyApp.apiKey) -----
function getKey() {
  return localStorage.getItem("studyApp.apiKey");
}
function saveKey() {
  const k = keyInput.value.trim();
  if (!k.startsWith("sk-ant-")) {
    keyError.textContent = "That doesn't look like an Anthropic key (should start with sk-ant-).";
    return;
  }
  localStorage.setItem("studyApp.apiKey", k);
  keyModal.classList.add("hidden");
  keyError.textContent = "";
  keyInput.value = "";
  // Resume a send that was blocked on the key.
  if (pendingMessage) {
    const m = pendingMessage; pendingMessage = null;
    sendTutor(m);
  }
}

// ----- Course system prompt -----
// TODO(studyapp): one-paragraph description of this course for the tutor system
// prompt. Inject the ingested course material (topics, formulas, decision rules)
// so the tutor genuinely "knows the course." See references/ai-tutor.md §5.
const COURSE_SYSTEM = "TODO(studyapp): one-paragraph description of this course for the tutor system prompt.";

// ============================================================
//  callAnthropic(prompt, opts?) → Promise<string>
//  GLOBAL helper (function declaration) so upload.js and any grading code can
//  reuse it. Returns the assistant's reply text. Throws on missing key / API /
//  network error. See references/ai-tutor.md §3.
// ============================================================
async function callAnthropic(prompt, opts = {}) {
  const key = getKey();
  if (!key) {
    // No key yet: surface the modal and throw so the caller can stop cleanly.
    if (keyModal) keyModal.classList.remove("hidden");
    setTimeout(() => keyInput && keyInput.focus(), 50);
    throw new Error("No Anthropic API key set. Paste your sk-ant- key in the popup and try again.");
  }

  const body = {
    model: "claude-opus-4-8",
    max_tokens: opts.maxTokens ?? 1024,
    system: opts.system ?? COURSE_SYSTEM,
    messages: opts.messages ?? [{ role: "user", content: prompt }],
  };

  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-api-key": key,
      "anthropic-version": "2023-06-01",
      "anthropic-dangerous-direct-browser-access": "true",
    },
    body: JSON.stringify(body),
  });

  if (!res.ok) {
    const errText = await res.text();
    let msg;
    try { msg = JSON.parse(errText).error?.message || errText; } catch { msg = errText; }
    throw new Error(msg);
  }
  const data = await res.json();
  return data.content?.[0]?.text || "";
}

// ----- Tutor chat state + rendering -----
let conversation = [];
let pendingMessage = null;

// TODO(studyapp): tailor the welcome line + suggested starter questions.
const SUGGESTED_QUESTIONS = [
  "Quiz me on the hardest topic in this course.",
  "I have an exam soon — where should I start?",
  "Explain the trickiest concept simply.",
];

function seedWelcome() {
  pushAssistant("Hi! I know your whole course and I'm here to drill you, explain anything, or walk through problems. Ask me anything, or pick a starter below.");
  renderChips();
}

function renderChips() {
  tutorChips.innerHTML = "";
  SUGGESTED_QUESTIONS.forEach(q => {
    const c = document.createElement("button");
    c.className = "chip";
    c.textContent = q;
    c.addEventListener("click", () => {
      tutorInput.value = q;
      tutorForm.requestSubmit();
    });
    tutorChips.appendChild(c);
  });
}

function pushUser(text) {
  conversation.push({ role: "user", content: text });
  renderMessages();
}
function pushAssistant(text, loading = false) {
  conversation.push({ role: "assistant", content: text, loading });
  renderMessages();
  return conversation.length - 1;
}
function updateAssistant(idx, text, loading) {
  conversation[idx].content = text;
  conversation[idx].loading = loading;
  renderMessages();
}

function renderMessages() {
  tutorMsgs.innerHTML = "";
  conversation.forEach(m => {
    const div = document.createElement("div");
    div.className = `msg ${m.role}${m.loading ? " loading" : ""}`;
    div.textContent = m.content;
    tutorMsgs.appendChild(div);
  });
  tutorMsgs.scrollTop = tutorMsgs.scrollHeight;
}

tutorForm.addEventListener("submit", (e) => {
  e.preventDefault();
  const text = tutorInput.value.trim();
  if (!text) return;
  tutorInput.value = "";
  tutorChips.innerHTML = "";
  sendTutor(text);
});

tutorInput.addEventListener("keydown", (e) => {
  if (e.key === "Enter" && !e.shiftKey) {
    e.preventDefault();
    tutorForm.requestSubmit();
  }
});

async function sendTutor(text) {
  if (!getKey()) {
    // Lazy key prompt: stash the message and open the modal; saveKey() resumes.
    pendingMessage = text;
    keyModal.classList.remove("hidden");
    setTimeout(() => keyInput.focus(), 50);
    return;
  }

  pushUser(text);
  const loadingIdx = pushAssistant("", true);
  tutorSend.disabled = true;

  // Conversation history for the API (strip the loading placeholder).
  const apiMessages = conversation.slice(0, -1).map(m => ({ role: m.role, content: m.content }));

  try {
    const reply = await callAnthropic(text, { messages: apiMessages, system: COURSE_SYSTEM });
    updateAssistant(loadingIdx, reply || "(no response)", false);
  } catch (err) {
    updateAssistant(loadingIdx, `⚠️ ${err.message}`, false);
  } finally {
    tutorSend.disabled = false;
    tutorInput.focus();
  }
}

// ============================================================
//  Boot — initial render from the URL hash.
// ============================================================
render((location.hash || "#upload").slice(1));   // TODO(studyapp): default page id
