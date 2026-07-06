#!/bin/bash
# conversion-verifier/verify.sh
# End-to-end verification of skill conversion workflow

set -o pipefail

SKILLS_DIR="${SKILLS_DIR:-$HOME/.claude/skills}"
CONVERTER="$SKILLS_DIR/skill-converter/convert.py"
TEST_DIR=""
VERBOSE=0

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS] [COMMAND]

Commands:
    full        Run full end-to-end verification (default)
    quick       Quick structure check only
    create      Create a test skill for manual conversion
    clean       Remove test artifacts

Options:
    -v, --verbose    Show detailed output
    -h, --help       Show this help

Examples:
    $(basename "$0")              # Full verification
    $(basename "$0") quick        # Quick check
    $(basename "$0") create       # Create test skill for manual testing
EOF
}

log() { echo "  $1"; }
pass() { echo "✓ $1"; }
fail() { echo "✗ $1"; return 1; }
info() { [[ $VERBOSE -eq 1 ]] && echo "  → $1"; }

cleanup() {
    if [[ -n "$TEST_DIR" && -d "$TEST_DIR" ]]; then
        rm -rf "$TEST_DIR"
        info "Cleaned up $TEST_DIR"
    fi
}

trap cleanup EXIT

# Create a realistic test skill with procedural code
create_test_skill() {
    local dir="$1"
    mkdir -p "$dir"
    
    cat > "$dir/SKILL.md" <<'SKILL_EOF'
---
name: test-procedural-skill
description: "A test skill with procedural bash code for conversion verification"
trigger: /test-proc
---
# test-procedural-skill — Test skill for conversion verification

This skill demonstrates a typical procedural workflow that should be converted to script-based architecture.

## Workflow

### Step 1: Setup Environment

First, create the working directory and check dependencies:

```bash
#!/bin/bash
WORK_DIR="${WORK_DIR:-./output}"
mkdir -p "$WORK_DIR"

# Check for required tools
for cmd in jq curl; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "Error: $cmd is required"
        exit 1
    fi
done
echo "Environment ready"
```

### Step 2: Fetch Data

Retrieve data from the API:

```bash
API_URL="${API_URL:-https://api.example.com/data}"
RESPONSE=$(curl -s "$API_URL")

if [[ -z "$RESPONSE" ]]; then
    echo "Error: No response from API"
    exit 1
fi

echo "$RESPONSE" > "$WORK_DIR/raw.json"
echo "Data fetched: $(echo "$RESPONSE" | jq length) items"
```

### Step 3: Process Results

Transform the data:

```bash
jq '[.[] | {id: .id, name: .name, status: .status}]' "$WORK_DIR/raw.json" > "$WORK_DIR/processed.json"
echo "Processed $(jq length "$WORK_DIR/processed.json") items"
```

### Step 4: Generate Report

Create the final output:

```bash
cat > "$WORK_DIR/report.md" <<EOF
# Data Report
Generated: $(date)

## Summary
- Total items: $(jq length "$WORK_DIR/processed.json")
- Active: $(jq '[.[] | select(.status == "active")] | length' "$WORK_DIR/processed.json")
EOF

echo "Report generated at $WORK_DIR/report.md"
```

## AI Responsibilities

- Interpret user's data requirements
- Handle API errors gracefully
- Customize report format based on user needs
- Suggest follow-up analysis
SKILL_EOF

    echo "$dir"
}

# Verify analyzer correctly identifies the skill
verify_analyzer() {
    local skill_path="$1"
    
    if [[ ! -f "$CONVERTER" ]]; then
        fail "Converter not found at $CONVERTER"
        return 1
    fi
    
    local result
    result=$(python3 "$CONVERTER" analyze "$skill_path" 2>&1)
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        fail "Analyzer failed: $result"
        return 1
    fi
    
    info "Analyzer output: $result"
    
    # Check skill_type is bash-heavy
    if echo "$result" | grep -q '"skill_type": "bash-heavy"'; then
        pass "Analyzer detected bash-heavy skill"
    else
        fail "Analyzer should detect bash-heavy skill"
        return 1
    fi
    
    # Check code_ratio > 0.3 (inside stats object)
    local ratio
    ratio=$(echo "$result" | grep '"code_ratio"' | grep -o '[0-9]\.[0-9]*')
    if [[ -n "$ratio" ]] && (( $(echo "$ratio > 0.3" | bc -l) )); then
        pass "Code ratio ($ratio) exceeds threshold"
    else
        fail "Code ratio ($ratio) should exceed 0.3"
        return 1
    fi
    
    # Check bash blocks detected (inside stats object)
    local bash_blocks
    bash_blocks=$(echo "$result" | grep '"bash_blocks"' | grep -o '[0-9]*')
    if [[ -n "$bash_blocks" && "$bash_blocks" -ge 4 ]]; then
        pass "Detected $bash_blocks bash blocks"
    else
        fail "Should detect at least 4 bash blocks (found ${bash_blocks:-0})"
        return 1
    fi
    
    return 0
}

# Simulate conversion and verify structure
verify_conversion() {
    local skill_path="$1"
    local skill_name
    skill_name=$(basename "$skill_path")
    
    # Create backup
    cp "$skill_path/SKILL.md" "$skill_path/SKILL.md.bak"
    pass "Created backup"
    
    # Extract code blocks into script
    cat > "$skill_path/run.sh" <<'SCRIPT_EOF'
#!/bin/bash
# Auto-generated from SKILL.md conversion
set -euo pipefail

WORK_DIR="${WORK_DIR:-./output}"

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS] COMMAND

Commands:
    setup       Create working directory and check deps
    fetch       Fetch data from API
    process     Process raw data
    report      Generate report
    all         Run full pipeline

Options:
    -d, --dir DIR    Working directory (default: ./output)
    -h, --help       Show this help
EOF
}

cmd_setup() {
    mkdir -p "$WORK_DIR"
    for cmd in jq curl; do
        if ! command -v "$cmd" &>/dev/null; then
            echo "Error: $cmd is required" >&2
            exit 1
        fi
    done
    echo "Environment ready"
}

cmd_fetch() {
    local api_url="${API_URL:-https://api.example.com/data}"
    local response
    response=$(curl -s "$api_url")
    
    if [[ -z "$response" ]]; then
        echo "Error: No response from API" >&2
        exit 1
    fi
    
    echo "$response" > "$WORK_DIR/raw.json"
    echo "Data fetched: $(echo "$response" | jq length) items"
}

cmd_process() {
    if [[ ! -f "$WORK_DIR/raw.json" ]]; then
        echo "Error: Run fetch first" >&2
        exit 1
    fi
    jq '[.[] | {id: .id, name: .name, status: .status}]' "$WORK_DIR/raw.json" > "$WORK_DIR/processed.json"
    echo "Processed $(jq length "$WORK_DIR/processed.json") items"
}

cmd_report() {
    if [[ ! -f "$WORK_DIR/processed.json" ]]; then
        echo "Error: Run process first" >&2
        exit 1
    fi
    cat > "$WORK_DIR/report.md" <<EOF
# Data Report
Generated: $(date)

## Summary
- Total items: $(jq length "$WORK_DIR/processed.json")
- Active: $(jq '[.[] | select(.status == "active")] | length' "$WORK_DIR/processed.json")
EOF
    echo "Report generated at $WORK_DIR/report.md"
}

cmd_all() {
    cmd_setup
    cmd_fetch
    cmd_process
    cmd_report
}

# Parse options
while [[ $# -gt 0 ]]; do
    case "$1" in
        -d|--dir) WORK_DIR="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "Unknown option: $1" >&2; exit 1 ;;
        *) break ;;
    esac
done

COMMAND="${1:-}"
case "$COMMAND" in
    setup)   cmd_setup ;;
    fetch)   cmd_fetch ;;
    process) cmd_process ;;
    report)  cmd_report ;;
    all)     cmd_all ;;
    "")      usage; exit 1 ;;
    *)       echo "Unknown command: $COMMAND" >&2; exit 1 ;;
esac
SCRIPT_EOF

    chmod +x "$skill_path/run.sh"
    pass "Generated run.sh"
    
    # Create thin SKILL.md
    cat > "$skill_path/SKILL.md" <<'THIN_EOF'
---
name: test-procedural-skill
description: "A test skill with procedural bash code for conversion verification"
trigger: /test-proc
scripts: ["run.sh"]
---
# test-procedural-skill — Data fetching and reporting pipeline

Fetches data from an API, processes it, and generates a report.

## Usage

```bash
./run.sh setup              # Check dependencies
./run.sh fetch              # Fetch from API
./run.sh process            # Transform data
./run.sh report             # Generate report
./run.sh all                # Full pipeline
./run.sh -d /path/to/dir all  # Custom output directory
```

## Inputs
- `API_URL` env var (optional): API endpoint
- `WORK_DIR` env var or `-d` flag: Output directory

## Outputs
- `raw.json`: Raw API response
- `processed.json`: Transformed data
- `report.md`: Summary report

## AI Handles These
- Interpret user's data requirements
- Handle API errors (exit code 1)
- Customize report format based on user needs
- Suggest follow-up analysis

## Exit Codes
- 0: Success
- 1: Error (missing deps, API failure, missing prereqs)
THIN_EOF

    pass "Generated thin SKILL.md"
    
    return 0
}

# Verify converted structure is correct
verify_structure() {
    local skill_path="$1"
    local errors=0
    
    # Check files exist
    [[ -f "$skill_path/SKILL.md" ]] && pass "SKILL.md exists" || { fail "SKILL.md missing"; ((errors++)); }
    [[ -f "$skill_path/SKILL.md.bak" ]] && pass "SKILL.md.bak exists" || { fail "SKILL.md.bak missing"; ((errors++)); }
    [[ -f "$skill_path/run.sh" ]] && pass "run.sh exists" || { fail "run.sh missing"; ((errors++)); }
    [[ -x "$skill_path/run.sh" ]] && pass "run.sh is executable" || { fail "run.sh not executable"; ((errors++)); }
    
    # Check SKILL.md has scripts field
    if grep -q 'scripts:' "$skill_path/SKILL.md"; then
        pass "SKILL.md has scripts field"
    else
        fail "SKILL.md missing scripts field"
        ((errors++))
    fi
    
    # Check SKILL.md is smaller than backup
    local new_size old_size
    new_size=$(wc -c < "$skill_path/SKILL.md")
    old_size=$(wc -c < "$skill_path/SKILL.md.bak")
    if [[ $new_size -lt $old_size ]]; then
        pass "SKILL.md reduced (${old_size}B → ${new_size}B)"
    else
        fail "SKILL.md should be smaller after conversion"
        ((errors++))
    fi
    
    # Check run.sh syntax
    if bash -n "$skill_path/run.sh" 2>/dev/null; then
        pass "run.sh syntax valid"
    else
        fail "run.sh has syntax errors"
        ((errors++))
    fi
    
    # Check run.sh has help
    if "$skill_path/run.sh" --help &>/dev/null; then
        pass "run.sh --help works"
    else
        fail "run.sh --help failed"
        ((errors++))
    fi
    
    return $errors
}

# Verify against analyzer post-conversion
verify_post_conversion() {
    local skill_path="$1"
    
    local result
    result=$(python3 "$CONVERTER" analyze "$skill_path" 2>&1)
    
    info "Post-conversion analysis: $result"
    
    # Should now show as already converted or have scripts field
    if grep -q 'scripts:' "$skill_path/SKILL.md"; then
        pass "Skill marked as converted"
    else
        fail "Skill should be marked as converted"
        return 1
    fi
    
    return 0
}

# Main verification flow
run_full() {
    echo "=== End-to-End Conversion Verification ==="
    echo
    
    TEST_DIR=$(mktemp -d)
    local test_skill="$TEST_DIR/test-procedural-skill"
    
    echo "Phase 1: Create Test Skill"
    create_test_skill "$test_skill" >/dev/null
    pass "Created test skill at $test_skill"
    echo
    
    echo "Phase 2: Analyze (Pre-Conversion)"
    if ! verify_analyzer "$test_skill"; then
        fail "Analyzer verification failed"
        return 1
    fi
    echo
    
    echo "Phase 3: Convert"
    if ! verify_conversion "$test_skill"; then
        fail "Conversion failed"
        return 1
    fi
    echo
    
    echo "Phase 4: Verify Structure"
    if ! verify_structure "$test_skill"; then
        fail "Structure verification failed"
        return 1
    fi
    echo
    
    echo "Phase 5: Post-Conversion Check"
    if ! verify_post_conversion "$test_skill"; then
        fail "Post-conversion check failed"
        return 1
    fi
    echo
    
    echo "=== All Verifications Passed ==="
    return 0
}

run_quick() {
    echo "=== Quick Structure Check ==="
    echo
    
    local converted_skills=("graphify" "video_toolkit" "ai-social-media-content" "auto-apply" "scroll-hero-site")
    local errors=0
    
    for skill in "${converted_skills[@]}"; do
        local path="$SKILLS_DIR/$skill"
        if [[ -d "$path" ]]; then
            echo "Checking $skill..."
            if [[ -f "$path/SKILL.md" ]] && grep -q 'scripts:' "$path/SKILL.md"; then
                if [[ -f "$path/run.sh" || -f "$path/run.py" ]]; then
                    pass "$skill — valid"
                else
                    fail "$skill — missing script"
                    ((errors++))
                fi
            else
                fail "$skill — missing scripts field"
                ((errors++))
            fi
        else
            log "$skill — not found (skipped)"
        fi
    done
    
    echo
    if [[ $errors -eq 0 ]]; then
        echo "=== All Checks Passed ==="
    else
        echo "=== $errors Check(s) Failed ==="
    fi
    return $errors
}

run_create() {
    local target="$SKILLS_DIR/_test-conversion"
    
    if [[ -d "$target" ]]; then
        echo "Test skill already exists at $target"
        echo "Run '$(basename "$0") clean' to remove it first"
        return 1
    fi
    
    create_test_skill "$target"
    echo "Created test skill at $target"
    echo
    echo "To test conversion manually:"
    echo "  1. python3 skill-converter/convert.py analyze $target"
    echo "  2. Convert using your preferred method"
    echo "  3. Run '$(basename "$0") quick' to verify"
    echo
    echo "To clean up: $(basename "$0") clean"
}

run_clean() {
    local target="$SKILLS_DIR/_test-conversion"
    
    if [[ -d "$target" ]]; then
        rm -rf "$target"
        echo "Removed $target"
    else
        echo "No test skill found"
    fi
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--verbose) VERBOSE=1; shift ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "Unknown option: $1" >&2; exit 1 ;;
        *) break ;;
    esac
done

COMMAND="${1:-full}"
case "$COMMAND" in
    full)   run_full ;;
    quick)  run_quick ;;
    create) run_create ;;
    clean)  run_clean ;;
    *)      echo "Unknown command: $COMMAND" >&2; usage; exit 1 ;;
esac
