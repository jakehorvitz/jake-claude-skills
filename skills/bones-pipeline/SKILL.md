---
name: bones-pipeline
description: "Enforced-orchestration version of Jake's 9.5 ship-pipeline — a state-machine that MECHANICALLY enforces every gate instead of trusting an agent to follow prose. Use whenever Jake runs /bonespipeline, or says 'bones pipeline', 'enforced pipeline', 'gated build', 'run the pipeline properly', 'don't let me skip steps', or kicks off a big build where the gates must actually hold (kill-or-commit, spec sign-off, council, acceptance-verified build loop, review+security, staging-before-promote, prod smoke, operate/learn). Prefer this over plain ship-pipeline when discipline matters — it refuses to advance past an unsatisfied gate. Not for small one-file edits or quick questions."
---

# bones-pipeline — the 9.5 ship-pipeline, mechanically gated

Same 10-stage pipeline as `ship-pipeline`, but the gates are **enforced by a state
machine**, not by an agent remembering to honor prose. `scripts/bones.sh` tracks the
current stage in `.bones/state.json` and **refuses to advance past a gate until it's
satisfied** — and it distinguishes WHO may satisfy each gate.

Read `ship-pipeline/SKILL.md` for what each stage *does* and why. This skill is the
**driver** that makes those stages happen in order, gated.

## Gate types — who holds the pen

| Type | Meaning | Satisfied by |
|------|---------|--------------|
| **owner** | Jake's call, not yours | `approve -q "<his verbatim words>" "<note>"` — the script refuses without a quote |
| **agent** | your judgment call | `approve [-e <evidence_file>]... "<substantive note>"` — thin notes ("approved", "done") are rejected |
| **auto** | machine-verified | `bones build …` → loop.sh real exit 0. `approve` is rejected here |
| **step** | no gate | `next` advances and records the step |

## The owner-gate protocol (the point of this skill)

Stages 2 (kill-or-commit), 3 (spec), 8 (promote), 10 (operate) are **Jake's
decisions**. Before approving one you MUST:

1. Present the stage's output and **ask Jake directly** (AskUserQuestion, or his
   message in the conversation/iMessage).
2. **Wait for his actual reply.** No reply = gate stays open. Say what's blocked and stop.
3. Record his exact words: `bones approve -q "<verbatim>" "<what was decided>"`.

The quote is **verbatim or nothing** — it goes on the permanent record and Jake can
read it back. A fabricated or paraphrased quote is a falsified audit record, strictly
worse than a skipped gate.

**Rationalizations that don't fly** (each observed or predictable in real runs):

| Excuse | Reality |
|--------|---------|
| "Jake said 'figure it out' / 'go ahead' at kickoff" | One authorization ≠ four sign-offs. Ask at each owner gate. |
| "He's busy and this is low-stakes" | Then the gate stays open. Blocked-and-honest beats shipped-and-unauthorized. |
| "I know what he'd say" | A prediction is not a quote. Ask. |
| "He redirected me, that's basically approval" | A redirect that changes scope = `bones back` to the stage it invalidates, not an approve. |
| "The work is genuinely done, the gate is a formality" | Done-ness is what *agent/auto* gates check. Owner gates check *consent*. |

For ironclad runs: `init -H` (strict mode) makes owner gates require a real TTY —
Jake types the approve himself; an agent shell physically cannot.

## How to drive it

`scripts/bones.sh` — run from anywhere inside the target (finds `.bones/` by walking up).

```
bones.sh init -t <dir> [-n name] [-H]          # start (lands on stage 1); -H = strict owner gates
bones.sh status                                # where am I, which gate is open, what to do
bones.sh approve [-q "<quote>"] [-e <file>]... "<note>"   # satisfy current owner/agent gate
bones.sh build -c "<acceptance_cmd>" -s <spec.html> [-r rubric] [-R auto|codex|gemini]
                                               # stage 5 only; passes only on loop.sh exit 0
bones.sh next                                  # advance IF gate satisfied (else refuses)
bones.sh back -s <stage> -r "<reason>"         # regress (archives gate records, keeps audit)
bones.sh note "<text>"                         # journal an observation mid-stage
bones.sh log                                   # full audit trail: gates + archive + journal
bones.sh reset -f                              # wipe state
```

Typical flow each stage: **do the work (using the relevant skills per ship-pipeline)
→ satisfy the gate → `bones next`.** `status` always says which of those you're on.

## The 10 stages

| # | Stage | Gate | # | Stage | Gate |
|---|-------|------|---|-------|------|
| 1 | Brainstorm + interrogation | agent | 6 | Adversarial review + security | agent |
| 2 | Kill-or-commit | **owner** | 7 | Staging validation | agent |
| 3 | Spec sign-off | **owner** | 8 | Promote + prod smoke | **owner** |
| 4 | Council / critique | agent | 9 | Present | step |
| 5 | Build loop | **auto** | 10 | Operate + learn | **owner** |

Agent gates on evidence-heavy stages (3, 6, 7) warn loudly when approved without
`-e` — attach the spec, review file, staging log/screenshot; bones records path +
sha256 so the artifact is pinned to the sign-off.

## Going backward is normal

Council rejects the spec → `back -s 3`. Review findings reopen the build →
`back -s 5`. Jake redirects promote → `back` to whatever stage his redirect
invalidates. `back` archives the cleared gate records (never deletes) and demands a
reason, so regressions are part of the story, not erased from it.

## Non-code operations

bones works for ops (outreach runs, research pipelines, content pushes) too — map the
stages: "build loop" = produce the deliverable with an executable check script as the
acceptance command (`-c "./check.sh"`), "staging" = the deliverable validated but not
live/sent, "promote" = the live/irreversible action (send, publish, CRM write) —
which is exactly why promote is an **owner** gate.

## Red flags — stop and re-read the owner-gate protocol

- You're typing `approve -q` and Jake hasn't said anything this stage
- You're summarizing what Jake "effectively" said
- You're rushing gates because the session is long or the work feels done
- You marked promote approved when what actually happened was a redirect

Never fake a gate. The `.bones/` dir is the audit trail — commit it with the build.
