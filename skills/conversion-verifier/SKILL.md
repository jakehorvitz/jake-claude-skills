---
name: conversion-verifier
description: "Verify skill conversion workflow from MD to script-based architecture"
trigger: /verify-conversion
scripts: ["verify.sh"]
---
# conversion-verifier — End-to-end conversion workflow verification

Tests the complete skill conversion pipeline: analyze → convert → validate.

## Usage

```bash
./verify.sh              # Full end-to-end verification
./verify.sh quick        # Quick check of existing converted skills
./verify.sh create       # Create test skill for manual conversion testing
./verify.sh clean        # Remove test artifacts
./verify.sh -v full      # Verbose output
```

## Inputs
- No required inputs for `full` or `quick`
- `create` places test skill at `~/.claude/skills/_test-conversion`

## Outputs
- Pass/fail status for each verification phase
- Exit code 0 on success, 1 on failure

## Verification Phases (full)
1. **Create Test Skill** — Generate realistic procedural skill with 4+ bash blocks
2. **Analyze Pre-Conversion** — Confirm analyzer detects bash-heavy, code_ratio > 0.3
3. **Convert** — Create backup, extract to run.sh, write thin SKILL.md
4. **Verify Structure** — Check files, scripts field, size reduction, syntax, help
5. **Post-Conversion Check** — Confirm skill marked as converted

## AI Handles These
- Interpreting verification failures
- Suggesting fixes for failed conversions
- Deciding when to run `quick` vs `full`

## Exit Codes
- 0: All verifications passed
- 1: One or more verifications failed
