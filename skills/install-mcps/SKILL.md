---
name: install-mcps
description: "Install a curated set of high-value Claude Code MCP servers & plugins (Playwright, Context7, Sequential Thinking, OpenAI Codex, Knowledge Graph Memory). Use whenever Jake wants to set up, install, add, or recommend MCP servers / plugins for a new machine or repo — e.g. 'install my MCPs', 'set up the best MCP servers', 'add Context7 / Playwright / sequential thinking', 'what MCPs should I add to this project', or onboarding Claude Code on a fresh checkout."
trigger: /install-mcps
---

# install-mcps — curated Claude Code MCP setup

Install five high-leverage MCP servers/plugins into Claude Code. Run them **one at a time**,
confirm each connects before moving on, and stop + report the exact error on any failure.

## The five

| # | Tool | What it adds | Install command |
|---|------|--------------|-----------------|
| 1 | **Playwright** | Real browser control — click, fill forms, scrape, UI test | `claude mcp add playwright -- npx @playwright/mcp@latest` |
| 2 | **Context7** | Pulls live, current library docs into context so Claude stops using stale APIs | `claude mcp add --scope user context7 -- npx -y @upstash/context7-mcp` |
| 3 | **Sequential Thinking** | Anthropic-built; makes Claude plan a problem step-by-step before coding | `claude mcp add sequential-thinking -- npx -y @modelcontextprotocol/server-sequential-thinking` |
| 4 | **Codex plugin** | OpenAI Codex as a second-opinion reviewer inside Claude Code | `/plugin marketplace add openai/codex-plugin-cc` then `/plugin install codex@codex-plugin-cc` |
| 5 | **Knowledge Graph Memory** | Local JSON persistent memory across sessions (entities/relations/observations) | `claude mcp add --scope project memory -e MEMORY_FILE_PATH=./.claude/memory.json -- npx -y @modelcontextprotocol/server-memory` |

## Scope notes
- `--scope user` (Context7) → available in every project.
- `--scope project` (Memory) → scoped to the current repo, writes `./.claude/memory.json`. Add that file to `.gitignore` if the memory shouldn't be committed.
- No `--scope` (Playwright, Sequential Thinking) → defaults to local/this-project.

## Master prompt (install all five)
Paste / execute this to do the whole set at once:

```
Install these 5 MCP servers and plugins for me, one at a time. After each command, confirm it ran successfully before moving to the next. If any command fails, stop and tell me the exact error.

1. claude mcp add playwright -- npx @playwright/mcp@latest
2. claude mcp add --scope user context7 -- npx -y @upstash/context7-mcp
3. claude mcp add sequential-thinking -- npx -y @modelcontextprotocol/server-sequential-thinking
4. /plugin marketplace add openai/codex-plugin-cc
   /plugin install codex@codex-plugin-cc
5. claude mcp add --scope project memory -e MEMORY_FILE_PATH=./.claude/memory.json -- npx -y @modelcontextprotocol/server-memory

After all five are installed, run /mcp to list every connected server and confirm everything shows as connected.
```

## After installing
- Run `/mcp` to verify every server shows **connected**.
- The Codex plugin requires an OpenAI key/login the first time it's invoked.

## Jake-specific note
Some of these overlap with what's already on Jake's main setup: he already has persistent memory
(Mem0 + the graphify knowledge graph) and Playwright-based browsing (`browser.py`, Claude-in-Chrome).
On his primary machine, **Context7** and **Sequential Thinking** are the highest-value adds; the
**Memory** MCP is mainly useful for a fresh repo that has no other memory layer. Mention this rather
than blindly installing duplicates.
