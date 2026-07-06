---
name: skill-converter
description: "Convert SKILL.md files into script-based skills. AI reads the thin SKILL.md for reasoning (when to trigger, inputs/outputs, edge cases), then executes the script. Use when Jake says 'convert this skill', 'make this a script', 'scriptify', or wants to convert downloaded/new skills to the script-based format."
trigger: /convert-skill
scripts: ["convert.py"]
---
# skill-converter — transform instruction-based skills into script-based skills

Converts a SKILL.md (prose instructions for AI) into:
1. A **thin SKILL.md** — trigger conditions, brief description, I/O spec, edge cases
2. An **executable script** — does 90% of the work (bash for simple, python for complex)

AI's role after conversion:
- Decides when to trigger (reads thin SKILL.md)
- Executes the script
- Handles edge cases and user interaction
- Interprets/presents output

## Usage
```
/convert-skill <path-to-skill>           # convert one skill
/convert-skill --all                     # convert all skills in ~/.claude/skills
/convert-skill --preview <path>          # show what would be created without writing
```

## Inputs
- Path to a SKILL.md file OR --all flag
- Optional: --preview for dry run

## Outputs
- Thin SKILL.md (overwrites original)
- run.sh or run.py in same directory
- Optional helper scripts

## Edge Cases (AI handles these)
- Skill is already script-based → skip, report "already converted"
- Skill has no procedural steps → keep as-is, it's a reasoning-only skill
- Skill references external tools (MCP, other skills) → preserve references in thin SKILL.md
- Complex multi-phase workflow → may need multiple scripts or a main + helpers

## How to Convert (for AI reference)

1. **Analyze the original SKILL.md:**
   - Extract: name, description, trigger from frontmatter
   - Identify: procedural steps (bash blocks, numbered instructions)
   - Identify: AI-reasoning sections (edge cases, when-to-use, input interpretation)
   - Identify: external dependencies (MCPs, other skills, APIs)

2. **Decide script type:**
   - Bash if: mostly shell commands, file operations, simple conditionals
   - Python if: complex logic, API calls, data processing, multiple phases

3. **Extract procedural code into script:**
   - All bash blocks → script
   - Step-by-step instructions → script functions
   - Add proper error handling, exit codes
   - Add --help flag
   - Make executable (chmod +x)

4. **Write thin SKILL.md:**
   ```yaml
   ---
   name: original-name
   description: "original description"
   trigger: /original-trigger
   scripts: ["run.sh"]  # or ["run.py"] or ["run.sh", "helpers.py"]
   ---
   # skill-name — one-line summary
   
   Brief description (2-3 sentences) of what this does and when to use it.
   
   ## Inputs
   - What the user provides
   - What the script expects
   
   ## Outputs  
   - What the script produces
   - What AI should do with output
   
   ## Edge Cases
   - When AI needs to intervene
   - Error conditions to handle
   - User clarifications needed
   
   ## External Dependencies
   - MCPs used
   - Other skills chained
   - APIs called
   ```

5. **Test:** Run the script standalone to verify it works.
