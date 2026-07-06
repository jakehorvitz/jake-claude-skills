---
name: studyapp
description: "Build a complete offline study app for any class from your course materials. Ingests Canvas files (API token), a folder you point at, or in-app uploads; generates timed mocks, drills, topic practice, explanations, and auto-picked course-specific modes; includes a browser AI tutor. Use when Jake says 'make a study app', 'study for [class]', 'build me exam prep', or names a course to study."
trigger: /studyapp
---

# /studyapp

Build a working, offline, browser-based study app for any class — modeled on the proven
**Stats FINAL Tutor** (`~/Desktop/STATS EXAM 2 STUDY GUIDE/stats-tutor/`, the canonical example).

Vanilla HTML/CSS/JS, no build step, launched by double-clicking `start.command`.

## Usage

```
/studyapp                          # ask which class, then build
/studyapp <class name>             # e.g. /studyapp ARTHST 71
/studyapp <class> --folder <path>  # ingest a specific folder of materials
/studyapp <class> --canvas         # pull materials from Canvas (needs CANVAS_API_TOKEN)
```

## The 5-phase build

Follow these phases in order. Read the linked reference before doing each phase's work.

### Phase 1 — Gather materials  (see `references/canvas-intake.md`)
Three intake paths, combine freely:
- **Canvas auto-scan** — if `CANVAS_API_TOKEN` is in `~/Desktop/Personal Jarvis/.env`, run
  `scaffold/canvas_fetch.py` to download the named course's Files/Modules into `_work/canvas/`.
  If no token, explain the one-time setup and fall back.
- **Folder** — Jake points at a folder; ingest everything in it.
- **In-app upload** — always wired into the built app (see Phase 4); no action needed at build time.

Extract: text → `_work/sources_text/`, images → `_work/jpg/` + `photos_*.json`.
If no materials at all, ask what the class covers and generate from the topic list.

### Phase 2 — Detect subject → select modes  (see `references/mode-catalog.md`)
Read the material, infer the subject, assemble the mode set:
- **Always:** Timed mock exams · Rapid drills · Topic practice · Explanations + mistake review.
- **Course-specific:** pick from the catalog (image-ID, vocab match, formula/critical-value drill,
  decision tree, diagram labeling, essay outline) OR invent a mode if the subject needs one.
- Confirm the auto-picked set with Jake before building.

### Phase 3 — Generate content  (see `references/architecture.md`)
- Mine questions/lessons/vocab/answer-keys from materials first (prefer real answer-key numbers).
- AI-fill gaps so each mode has enough volume to study.
- Output as JS content modules that register on the global `CONTENT` map (one module per topic/mode area).

### Phase 4 — Scaffold the app  (see `references/architecture.md`, `ai-tutor.md`, `in-app-upload.md`)
Copy `scaffold/*` into the new app folder, then fill it in:
- `index.html`, `styles.css`, `app.js` (router/tutor), generated content modules.
- Mock engine with real countdown + auto-submit.
- AI tutor slide-over + one-time API-key modal (browser→Anthropic, `claude-opus-4-8`).
- "Add materials" page from `scaffold/upload.js` (in-app upload).
- `start.command` (`python3 -m http.server`), `chmod +x`.

### Phase 5 — Launch
- Create the app in a **new Desktop folder named per class**.
- Tell Jake to double-click `start.command` and open the local URL.

## Checklist (create a TodoWrite item per line)
- [ ] Phase 1: materials gathered (Canvas / folder / none→topic list) and extracted to `_work/`
- [ ] Phase 2: subject detected, modes chosen (4 standard + course-specific), confirmed with Jake
- [ ] Phase 3: content mined + AI-filled, written as `CONTENT` modules
- [ ] Phase 4: app scaffolded (router, modes, mock timer, AI tutor, upload page, start.command)
- [ ] Phase 5: launched from Desktop folder, smoke-tested in browser
