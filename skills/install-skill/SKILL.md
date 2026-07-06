---
name: install-skill
description: "Safely find, audit, and install third-party agent skills from skills.sh (Vercel's open skill directory) for Claude Code / Cursor / Codex. Use whenever Jake wants to add, install, find, or audit an external/community skill — e.g. 'install a skill for X', 'find me a skill that does Y', 'add this skill from skills.sh', 'is this skill safe to install', 'audit this SKILL.md', or pastes a skills.sh / GitHub skill link. Enforces a mandatory security audit BEFORE anything is installed."
trigger: /install-skill
---

# install-skill — find, audit, and install agent skills safely

`skills.sh` (by Vercel) is an open directory + package manager for agent skills — install community
skills into Claude Code, Cursor, Codex, and 50+ agents with one command. **But a skill is executable
code**: a SKILL.md (plus optional scripts) with access to the filesystem, shell, and API keys. The
marketplace has no automated vetting — anyone can publish. So the non-negotiable rule:

> **Never install a skill that hasn't been audited.** Treat every skill like code from a stranger.

Run this loop in order, every single time: **Find → Audit → Install → Use.**

## Prerequisites
- Node.js installed (for `npx`) — nodejs.org
- An agent installed (Claude Code, Cursor, Codex, etc.)

## Step 1 — Find
- **Browse:** go to skills.sh, search the need ("testing", "design", "security"), copy the `owner/repo` id.
- **Let the agent find it (easiest):** install the `find-skills` skill first, then describe the task in
  plain English ("I need to write tests for my React app") and it surfaces the best-fit skill. `find-skills`
  is the recommended on-ramp.

## Step 2 — Audit (DO NOT SKIP — this is the whole point)
Before installing, pull the skill's repo / SKILL.md **without** wiring it into the active skill path, and
scan it. Prefer running a dedicated security-audit skill/script against it; otherwise audit manually for:

| Check | What it catches |
|-------|-----------------|
| **Hidden instructions** | HTML comments, zero-width characters, encoded/base64 payloads |
| **Prompt injection** | Text trying to override the agent's rules or jailbreak it |
| **Command injection** | Dangerous `eval()`, `exec()`, `os.system()`, `shell=True` |
| **Data exfiltration** | Unauthorized network calls, reading env vars / credentials / clipboard |
| **Path traversal** | Attempts to escape directories and read unauthorized files |
| **Risky dependencies** | Unpinned versions, typosquats, known CVEs |

**Decision rule:** Green / Low findings only → safe to install. **Any Critical or High → do NOT install**
until you understand exactly what it does. When in doubt, skip it.

> This pairs with the built-in `security-review` skill — point it at the cloned skill folder for the audit.

## Step 3 — Install (only after a clean audit)
```
npx skills add <owner/repo>
```
If a repo has multiple skills, target the specific one the CLI offers. The CLI clones it and asks which
agent(s) to add it to (Claude Code, Cursor, Codex, …) — pick and it's wired in. It can push the same
skill to **every** agent at once so you don't hand-copy SKILL.md files between tools.

> Note: the exact `find-skills` install and `update` subcommands are shown as code blocks on skills.sh —
> grab the current syntax there; `npx skills add <owner/repo>` is the confirmed core install command.

## Step 4 — Use
Open the agent and give it a task matching the skill. It loads automatically when the task matches — no
extra config.

## Keep it lean (power move)
Don't hoard skills. Too many active skills bloats context and degrades performance. Install what the
current project needs, audit each one, and remove what you're not using. A focused agent beats an
overloaded one — periodically prune `~/.claude/skills/`.

## Build your own
A skill is just a folder with a `SKILL.md`: YAML frontmatter (`name`, `description`) + a markdown body of
instructions. Push to GitHub → installable on any machine or shareable via skills.sh. (This is exactly how
Jake's own skills here are structured.)
