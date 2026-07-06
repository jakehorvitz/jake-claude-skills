# Jake's Claude Skills

Personal skill library for Claude/Oz agents. Skills follow a **script-based architecture** where procedural work is handled by executable scripts, and AI handles reasoning, edge cases, and user interaction.

## Architecture

```
~/.claude/skills/<skill-name>/
├── SKILL.md          # Thin trigger doc (AI reasoning)
├── run.sh / run.py   # Script that does 90% of work
├── SKILL.md.bak      # Original backup (if converted)
└── [other assets]    # Templates, references, etc.
```

### SKILL.md (Thin Format)

```yaml
---
name: skill-name
description: "Trigger description for AI to decide when to use"
trigger: /command
scripts: ["run.sh"]  # Points to executable(s)
---
# skill-name — one-line summary

Brief description (2-3 sentences).

## Usage
[Script commands with examples]

## Inputs
[What user provides, what script expects]

## Outputs
[What script produces, what AI does with output]

## AI Handles These
[Reasoning-heavy parts: edge cases, creative decisions, user interaction]

## Edge Cases
[When AI needs to intervene]
```

### AI's Role

1. **Triggers** — Reads SKILL.md to decide when to use the skill
2. **Executes** — Runs the script with appropriate arguments
3. **Handles signals** — Script uses exit codes/JSON to signal when AI intervention needed
4. **User interaction** — Clarifications, creative decisions, presenting results

### Script Conventions

- **Exit code 0** — Success, continue
- **Exit code 1** — Error, report to user
- **Exit code 2** — Needs user decision (script outputs context as JSON)
- **Exit code 3** — Needs AI intervention (e.g., dispatch subagents)
- **JSON output** — Use for structured data AI needs to process

## Skills

### Script-Based (Converted)

| Skill | Description | Script |
|-------|-------------|--------|
| `graphify` | Folder → knowledge graph | `run.py` |
| `video_toolkit` | AI video production | `run.sh` |
| `ai-social-media-content` | Social media content via belt CLI | `run.sh` |
| `auto-apply` | Automated job applications | `run.sh` |
| `scroll-hero-site` | Cinematic scroll landing pages | `run.sh` |
| `skill-converter` | Convert SKILL.md to script-based | `convert.py` |

### Reasoning-Only

These skills are AI guidance documents without procedural code:

- `daily-brief` — Morning ops digest
- `outreach` — Cold email/DM drafting
- `studyapp` — Study app builder
- `ponytail` — Lazy/minimal solutions
- `jakevoice` — Jake's writing voice
- `contract-review` — Legal document review
- `policy-memo` — Policy/governance writing
- `deal-prep` — Meeting/negotiation prep
- `social-content` — Social media content strategy
- `content-repurposer` — Long-form → platform-native
- `real-estate-listing` — Property marketing copy
- `pitch-deck` — Investor deck builder
- `resume-optimizer` — Resume tailoring
- `photo-prompts` — AI image editing prompts
- `lecture-notes` — Course material → study notes
- `web-scraping` — Apify/Crawlee patterns
- `hook-writer-sms` — Social media hooks
- `carousel-writer-sms` — Carousel content
- `content-strategy-sms` — Content planning
- `performance-analyzer-sms` — Social analytics
- `install-skill` — External skill installer
- `install-mcps` — MCP server installer

## Converting Skills

### Analyze a Skill

```bash
python3 skill-converter/convert.py analyze <path-to-skill>
python3 skill-converter/convert.py analyze --all
```

Output shows:
- `skill_type`: `bash-heavy`, `python-heavy`, `reasoning-only`
- `code_ratio`: Percentage of content that's code blocks
- `external_deps`: MCPs and other skills referenced

### When to Convert

Convert if:
- `skill_type` is `bash-heavy` or `python-heavy`
- `code_ratio` > 0.1 (10%+ is procedural code)
- Skill has clear step-by-step workflow

Keep as reasoning-only if:
- `skill_type` is `reasoning-only`
- Skill is guidelines/templates for AI to follow
- Code blocks are examples, not procedures

### Manual Conversion

1. **Read the original SKILL.md**
2. **Extract procedural code** → `run.sh` or `run.py`
3. **Write thin SKILL.md** with triggers, I/O, edge cases
4. **Test the script** runs standalone
5. **Backup original** as `SKILL.md.bak`

## Adding New Skills

### From skills.sh

```bash
# Use install-skill to audit and install
/install-skill
```

### Manual

1. Create directory: `mkdir ~/.claude/skills/my-skill`
2. Create `SKILL.md` (thin format if script-based)
3. Create `run.sh` or `run.py` if needed
4. Make executable: `chmod +x run.sh`

## Testing

Run the test suite to verify all skills and scripts:

```bash
./test.sh              # Run all tests
./test.sh quick        # Syntax checks only (fast)
./test.sh scripts      # Script syntax + executability
./test.sh structure    # SKILL.md validation
./test.sh analyzer     # Skill converter tests
./test.sh git          # Repository setup checks
```

Test coverage:
- **Bash/Python syntax** — All scripts compile without errors
- **Executability** — Scripts have execute permissions
- **SKILL.md structure** — Converted skills have `scripts` field, reasoning-only skills don't
- **Help commands** — Scripts respond to `--help` or `help`
- **Analyzer** — Skill converter correctly categorizes skills
- **Backups** — Converted skills have `.bak` files
- **Git setup** — Remote configured and reachable

## Development

```bash
# Run full test suite
./test.sh

# Analyze all skills
python3 skill-converter/convert.py analyze --all

# Test a specific script
./graphify/run.py --help
./video_toolkit/run.sh help
```

## License

Personal use. Skills may reference external tools with their own licenses.
