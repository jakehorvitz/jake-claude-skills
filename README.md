# Jake's Claude Code Skills — Setup Pack

Jake's full markdown skills library for [Claude Code](https://claude.ai/code), plus the
**bones-pipeline** (the enforced, gated big-build pipeline). Drop these into Claude Code and
every skill auto-triggers from its description.

## What's inside `skills/`
- **bones-pipeline/** — state-machine version of the ship pipeline that mechanically enforces
  every gate (spec sign-off → council → acceptance-verified build loop → review+security →
  staging → prod smoke). Includes `scripts/bones.sh`.
- **ship-pipeline/**, **loop/** — the underlying big-build + build-loop skills bones depends on.
- ~30 more skills — human-writing, deep-research, studyapp, lecture-notes, ui-ux-pro-max,
  impeccable, scroll-hero-site, the playwright/cypress test + debug skills, graphify, web-scraping,
  install-mcps / install-skill, and more.

> Note: this is a curated public subset of Jake's library — the personal/brand skills (his voice,
> outreach, client-specific ones) are left out on purpose.

## Install (macOS, ~2 min)
1. Have **Claude Code** installed (`curl -fsSL https://claude.ai/install.sh | bash`).
2. Clone and copy the skills into your Claude skills directory:
   ```bash
   git clone https://github.com/jakehorvitz/jake-claude-skills.git
   mkdir -p ~/.claude/skills
   cp -R jake-claude-skills/skills/* ~/.claude/skills/
   ```
   Each skill should now sit at `~/.claude/skills/<skill-name>/SKILL.md`.
3. Restart Claude Code. Skills load automatically — no config needed.

## Using bones-pipeline
In any repo, tell Claude: **"run the bones pipeline"** (or `/bonespipeline`). It refuses to
advance past an unsatisfied gate — use it when the discipline has to actually hold. For a lighter
build-until-it-passes loop, use the **loop** skill instead.

## Notes
- A few skills expect companion plugins/MCPs (council, chrome-devtools, playwright). They degrade
  gracefully — the pipeline still runs; those stages just no-op if the plugin isn't installed.
- These are prompt/instruction files plus a couple of shell scripts — nothing phones home. Read any
  `SKILL.md` before running if you want to see exactly what it does.
