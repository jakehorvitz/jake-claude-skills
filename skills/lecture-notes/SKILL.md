---
name: lecture-notes
description: "Turn a lecture, reading, recording, or slide deck into clean, structured study notes — and optionally feed them into studyapp or graphify. Use whenever Jake wants to 'take notes on this lecture', 'summarize this reading/chapter', 'notes from these slides', 'turn this recording/transcript into notes', or condense course material for a class. Chains studyapp (quiz/exam prep) and graphify (knowledge graph)."
trigger: /lecture-notes
---

# lecture-notes — course material → structured notes

Condense lectures/readings/slides into notes Jake can actually study from. He's a UCSB student juggling
multiple classes, so optimize for *recall and exam-readiness*, not transcription.

## 1. Take the input
A transcript, recording (transcribe first), slide deck (`pptx`/`pdf`), reading (`pdf`), or pasted text.
Note the **course + topic** so the notes are labeled and routable.

## 2. Produce the notes
Default structure (adapt to the material):
- **TL;DR** — 3–5 sentences: what this session was actually about.
- **Key concepts** — each with a one-line definition in plain language.
- **Details / mechanisms** — the how/why, with the professor's framing preserved.
- **Examples** — concrete instances, worked problems, cases mentioned.
- **Terms & definitions** — a quick-reference glossary.
- **Likely exam material** — what a professor tends to test from this (flag emphasis cues: "this is important", repeated points, anything written on the board).
- **Open questions / gaps** — what wasn't clear or needs follow-up.

Keep it faithful — don't invent content the source didn't cover. Mark your own inferences as such.

## 3. Hand off (offer these)
- **Quiz me / build exam prep** → invoke `studyapp` to turn the notes into drills, flashcards, or a timed mock for that class.
- **Connect to the bigger picture** → invoke `graphify` to fold the notes into a knowledge graph across the course.
- **Polished doc** → render via `docx`/`pdf` if Jake wants a clean handout.

## Notes
- If the audio/transcript is messy, clean obvious transcription errors but don't change meaning.
- Match depth to Jake's need: a fast pre-exam skim vs. thorough first-pass notes are different jobs — ask if unclear.
