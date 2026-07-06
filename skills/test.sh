#!/bin/bash
# test.sh — Verify skill conversion workflow is operational
#
# Usage:
#   ./test.sh           # Run all tests
#   ./test.sh quick     # Syntax checks only
#   ./test.sh scripts   # Test script execution
#   ./test.sh analyzer  # Test skill-converter analyzer
#   ./test.sh git       # Test git/remote setup

# Don't use set -e as it interferes with test result counting

SKILLS_DIR="${SKILLS_DIR:-$(cd "$(dirname "$0")" && pwd)}"
cd "$SKILLS_DIR"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m' # No Color

PASSED=0
FAILED=0
SKIPPED=0

pass() { echo -e "${GREEN}✓${NC} $1"; PASSED=$((PASSED + 1)); }
fail() { echo -e "${RED}✗${NC} $1"; FAILED=$((FAILED + 1)); }
skip() { echo -e "${YELLOW}○${NC} $1 (skipped)"; SKIPPED=$((SKIPPED + 1)); }
section() { echo -e "\n${YELLOW}=== $1 ===${NC}"; }

# ============================================================
# Test: Bash Script Syntax
# ============================================================
test_bash_syntax() {
    section "Bash Script Syntax"
    for script in */run.sh; do
        if [ -f "$script" ]; then
            if bash -n "$script" 2>/dev/null; then
                pass "$script"
            else
                fail "$script — syntax error"
            fi
        fi
    done
}

# ============================================================
# Test: Python Script Syntax
# ============================================================
test_python_syntax() {
    section "Python Script Syntax"
    for script in */run.py */*.py; do
        if [ -f "$script" ]; then
            if python3 -m py_compile "$script" 2>/dev/null; then
                pass "$script"
            else
                fail "$script — syntax error"
            fi
        fi
    done
}

# ============================================================
# Test: Scripts Are Executable
# ============================================================
test_executable() {
    section "Scripts Executable"
    for script in */run.sh */run.py; do
        if [ -f "$script" ]; then
            if [ -x "$script" ]; then
                pass "$script is executable"
            else
                fail "$script is NOT executable"
            fi
        fi
    done
}

# ============================================================
# Test: SKILL.md Structure
# ============================================================
test_skill_structure() {
    section "SKILL.md Structure"
    for skill_dir in */; do
        skill_md="${skill_dir}SKILL.md"
        if [ -f "$skill_md" ]; then
            # Check for frontmatter
            if head -1 "$skill_md" | grep -q "^---$"; then
                # Check for required fields
                if grep -q "^name:" "$skill_md" && grep -q "^description:" "$skill_md"; then
                    # Check if script-based skill has scripts field
                    if [ -f "${skill_dir}run.sh" ] || [ -f "${skill_dir}run.py" ]; then
                        if grep -q "^scripts:" "$skill_md"; then
                            pass "${skill_dir%/} — has scripts field"
                        else
                            fail "${skill_dir%/} — missing scripts field for script-based skill"
                        fi
                    else
                        pass "${skill_dir%/} — reasoning-only skill"
                    fi
                else
                    fail "${skill_dir%/} — missing name or description"
                fi
            else
                fail "${skill_dir%/} — missing frontmatter"
            fi
        fi
    done
}

# ============================================================
# Test: Script Help Commands
# ============================================================
test_script_help() {
    section "Script Help Commands"
    
    # graphify
    if [ -f "graphify/run.py" ]; then
        if ./graphify/run.py --help >/dev/null 2>&1; then
            pass "graphify --help"
        else
            fail "graphify --help"
        fi
    fi
    
    # video_toolkit
    if [ -f "video_toolkit/run.sh" ]; then
        output=$(./video_toolkit/run.sh help 2>&1)
        if echo "$output" | grep -q "Video Toolkit CLI\|ERROR: Toolkit not found"; then
            pass "video_toolkit help"
        else
            fail "video_toolkit help"
        fi
    fi
    
    # ai-social-media-content
    if [ -f "ai-social-media-content/run.sh" ]; then
        output=$(./ai-social-media-content/run.sh help 2>&1)
        if echo "$output" | grep -q "AI Social Media Content CLI\|ERROR: belt CLI not found"; then
            pass "ai-social-media-content help"
        else
            fail "ai-social-media-content help"
        fi
    fi
    
    # auto-apply
    if [ -f "auto-apply/run.sh" ]; then
        output=$(./auto-apply/run.sh help 2>&1)
        if echo "$output" | grep -q "Auto-Apply Job Engine CLI\|ERROR: JobLaunch not found"; then
            pass "auto-apply help"
        else
            fail "auto-apply help"
        fi
    fi
    
    # scroll-hero-site
    if [ -f "scroll-hero-site/run.sh" ]; then
        if ./scroll-hero-site/run.sh help 2>&1 | grep -q "Scroll Hero Site Builder"; then
            pass "scroll-hero-site help"
        else
            fail "scroll-hero-site help"
        fi
    fi
}

# ============================================================
# Test: Skill Converter Analyzer
# ============================================================
test_analyzer() {
    section "Skill Converter Analyzer"
    
    if [ -f "skill-converter/convert.py" ]; then
        # Test single skill analysis
        output=$(python3 skill-converter/convert.py analyze ponytail 2>&1)
        if echo "$output" | grep -q '"skill_type"'; then
            pass "analyze single skill"
        else
            fail "analyze single skill"
        fi
        
        # Test --all analysis
        output=$(python3 skill-converter/convert.py analyze --all 2>&1)
        if echo "$output" | grep -q '"path"'; then
            pass "analyze --all"
        else
            fail "analyze --all"
        fi
        
        # Test skill type detection
        output=$(python3 skill-converter/convert.py analyze ponytail 2>&1)
        if echo "$output" | grep -q '"skill_type": "reasoning-only"'; then
            pass "correctly identifies reasoning-only skill"
        else
            fail "skill type detection"
        fi
        
        output=$(python3 skill-converter/convert.py analyze graphify 2>&1)
        if echo "$output" | grep -q '"already_converted": true'; then
            pass "correctly identifies converted skill"
        else
            fail "converted skill detection"
        fi
    else
        skip "skill-converter/convert.py not found"
    fi
}

# ============================================================
# Test: Git Setup
# ============================================================
test_git() {
    section "Git Setup"
    
    # Check if git repo
    if git rev-parse --git-dir >/dev/null 2>&1; then
        pass "is a git repository"
    else
        fail "not a git repository"
        return
    fi
    
    # Check remote
    if git remote get-url origin >/dev/null 2>&1; then
        remote=$(git remote get-url origin)
        pass "remote configured: $remote"
    else
        fail "no remote configured"
    fi
    
    # Check branch tracking
    if git rev-parse --abbrev-ref --symbolic-full-name @{u} >/dev/null 2>&1; then
        upstream=$(git rev-parse --abbrev-ref --symbolic-full-name @{u})
        pass "branch tracking: $upstream"
    else
        fail "branch not tracking remote"
    fi
    
    # Check clean working tree
    if [ -z "$(git status --porcelain)" ]; then
        pass "working tree clean"
    else
        skip "working tree has changes"
    fi
    
    # Check remote connectivity
    if git ls-remote origin HEAD >/dev/null 2>&1; then
        pass "remote is reachable"
    else
        fail "cannot reach remote"
    fi
}

# ============================================================
# Test: Backup Files Exist
# ============================================================
test_backups() {
    section "Backup Files"
    
    converted_skills=(graphify video_toolkit ai-social-media-content auto-apply scroll-hero-site)
    for skill in "${converted_skills[@]}"; do
        if [ -f "${skill}/SKILL.md.bak" ]; then
            pass "${skill}/SKILL.md.bak exists"
        else
            fail "${skill}/SKILL.md.bak missing"
        fi
    done
}

# ============================================================
# Summary
# ============================================================
summary() {
    section "Summary"
    echo -e "Passed:  ${GREEN}${PASSED}${NC}"
    echo -e "Failed:  ${RED}${FAILED}${NC}"
    echo -e "Skipped: ${YELLOW}${SKIPPED}${NC}"
    echo ""
    if [ $FAILED -eq 0 ]; then
        echo -e "${GREEN}All tests passed!${NC}"
        exit 0
    else
        echo -e "${RED}Some tests failed.${NC}"
        exit 1
    fi
}

# ============================================================
# Main
# ============================================================
case "${1:-all}" in
    quick)
        test_bash_syntax
        test_python_syntax
        ;;
    scripts)
        test_executable
        test_script_help
        ;;
    analyzer)
        test_analyzer
        ;;
    git)
        test_git
        ;;
    structure)
        test_skill_structure
        test_backups
        ;;
    all)
        test_bash_syntax
        test_python_syntax
        test_executable
        test_skill_structure
        test_script_help
        test_analyzer
        test_backups
        test_git
        ;;
    *)
        echo "Usage: ./test.sh [quick|scripts|analyzer|git|structure|all]"
        exit 1
        ;;
esac

summary
