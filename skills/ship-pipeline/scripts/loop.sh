#!/usr/bin/env bash
#
# loop.sh — ship-pipeline build loop (Ralph-style codex build loop).
#
# Iterates `codex` until the spec's ACCEPTANCE CHECKS pass or max iterations is hit.
# The binding gate is an EXECUTABLE acceptance command the ORCHESTRATOR runs itself
# (-c "<cmd>") — its real exit code decides pass/fail, so codex cannot mark its own
# homework. If no -c command is given, it falls back to codex's self-reported
# .loop/acceptance.json and loudly flags the gate as UNVERIFIED.
#
# Each iteration:
#   1) codex implements the next increment toward the spec
#   2) codex writes advisory .loop/acceptance.json + .loop/score.json
#   3) a DIFFERENT-model reviewer (gemini if authed, else codex) critiques the diff
#   4) the orchestrator runs the acceptance command -> real exit code = the gate
#   5) stop when the gate is green; else loop
#
# The rubric score (score.json) is advisory guidance + audit trail, never the gate
# (a self-scored number can be gamed — Goodhart's Law).
#
# Guardrails: operates only inside the target dir; refuses to run if the target
# looks like a production data store; never deletes data. codex is sandboxed with
# --cd <target>. This is a thin orchestrator — codex does the work.
#
# Usage:
#   loop.sh -t <target_dir> -s <spec.html> -r <rubric.html> -c "<acceptance_cmd>" \
#           [-a <anti_reqs.md>] [-m 8] [-p 90] [-M model] [-R auto|codex|gemini]
#   -c  acceptance command the orchestrator runs as the BINDING gate (e.g. "npm test").
#   -R  per-iteration reviewer model (default auto: gemini if authed, else codex).
#   -p  ADVISORY rubric target shown in output; does NOT gate the loop.
#
set -uo pipefail

TARGET="."
SPEC=""
RUBRIC="$HOME/.claude/skills/ship-pipeline/templates/rubric-seo.html"
ANTI=""
MAX_ITERS=8
THRESHOLD=90   # advisory rubric target only — the acceptance command is the real gate
MODEL=""
ACCEPT_CMD=""
REVIEWER="auto"
REVIEW_TIMEOUT=180

die() { printf 'loop.sh: %s\n' "$1" >&2; exit 1; }

while getopts ":t:s:r:a:m:p:M:c:R:h" opt; do
  case "$opt" in
    t) TARGET="$OPTARG" ;;
    s) SPEC="$OPTARG" ;;
    r) RUBRIC="$OPTARG" ;;
    a) ANTI="$OPTARG" ;;
    m) MAX_ITERS="$OPTARG" ;;
    p) THRESHOLD="$OPTARG" ;;
    M) MODEL="$OPTARG" ;;
    c) ACCEPT_CMD="$OPTARG" ;;
    R) REVIEWER="$OPTARG" ;;
    h) grep '^#' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    :) die "option -$OPTARG requires an argument" ;;
    \?) die "unknown option -$OPTARG" ;;
  esac
done

command -v codex >/dev/null 2>&1 || die "codex CLI not found on PATH"
[ -d "$TARGET" ] || die "target dir not found: $TARGET"
[ -f "$RUBRIC" ] || die "rubric not found: $RUBRIC"
[ -n "$SPEC" ] && [ ! -f "$SPEC" ] && die "spec not found: $SPEC"
case "$MAX_ITERS" in (''|*[!0-9]*) die "max-iters must be an integer" ;; esac
case "$THRESHOLD" in (''|*[!0-9]*) die "threshold must be an integer" ;; esac
case "$REVIEWER" in (auto|codex|gemini) ;; (*) die "reviewer must be auto|codex|gemini" ;; esac

TARGET="$(cd "$TARGET" && pwd)"

# Fresh-data guardrail: refuse obvious production data stores.
case "$TARGET" in
  *prod*|*production*|*/data/live*|*/var/lib/*)
    die "refusing to loop inside what looks like a production/data path: $TARGET (fresh-data rule)" ;;
esac

LOOP_DIR="$TARGET/.loop"
mkdir -p "$LOOP_DIR"
SCORE_FILE="$LOOP_DIR/score.json"
ACCEPT_FILE="$LOOP_DIR/acceptance.json"

model_flag=()
[ -n "$MODEL" ] && model_flag=(--model "$MODEL")

# Portable timeout (macOS has no `timeout`/`gtimeout`). Uses perl's alarm.
run_with_timeout() {
  local secs="$1"; shift
  perl -e 'my $s=shift; my $pid=fork; if(!defined $pid){exit 127}
           if($pid==0){exec @ARGV; exit 127}
           local $SIG{ALRM}=sub{kill "TERM",$pid; sleep 1; kill "KILL",$pid; exit 124};
           alarm $s; waitpid $pid,0; exit($? >> 8)' "$secs" "$@"
}

# Is the gemini CLI usable headlessly (installed AND an auth method configured)?
gemini_ready() {
  command -v gemini >/dev/null 2>&1 || return 1
  [ -n "${GEMINI_API_KEY:-}" ] && return 0
  [ -n "${GOOGLE_API_KEY:-}" ] && return 0
  grep -qiE '"(selectedAuthType|authType)"' "$HOME/.gemini/settings.json" 2>/dev/null && return 0
  return 1
}

# Resolve the per-iteration reviewer: prefer a DIFFERENT model than the builder.
resolve_reviewer() {
  case "$REVIEWER" in
    codex) echo codex ;;
    gemini) gemini_ready && echo gemini || echo codex ;;
    auto) gemini_ready && echo gemini || echo codex ;;
  esac
}

# Advisory: weighted rubric total from .loop/score.json. Prefers jq; falls back to grep.
read_score() {
  [ -f "$SCORE_FILE" ] || { echo 0; return; }
  if command -v jq >/dev/null 2>&1; then
    jq -r '.score // 0' "$SCORE_FILE" 2>/dev/null | head -1
  else
    grep -oE '"score"[[:space:]]*:[[:space:]]*[0-9.]+' "$SCORE_FILE" 2>/dev/null \
      | grep -oE '[0-9.]+' | head -1
  fi
}

# Fallback gate (only when no -c command): codex's SELF-REPORTED acceptance.json.
# "yes" only when every criterion passes and there are zero blocking failures.
acceptance_self_report() {
  [ -f "$ACCEPT_FILE" ] || { echo "no"; return; }
  if command -v jq >/dev/null 2>&1; then
    local blocking fails
    blocking="$(jq -r '(.blocking_failures // []) | length' "$ACCEPT_FILE" 2>/dev/null)"
    fails="$(jq -r '[(.acceptance // {}) | to_entries[] | select(.value != "pass")] | length' "$ACCEPT_FILE" 2>/dev/null)"
    if [ "${blocking:-1}" = "0" ] && [ "${fails:-1}" = "0" ]; then echo "yes"; else echo "no"; fi
  else
    if grep -qE '"(fail|blocked|error|pending)"' "$ACCEPT_FILE" 2>/dev/null; then echo "no"
    elif grep -qE '"blocking_failures"[[:space:]]*:[[:space:]]*\[[[:space:]]*\]' "$ACCEPT_FILE" 2>/dev/null; then echo "yes"
    elif grep -q '"blocking_failures"' "$ACCEPT_FILE" 2>/dev/null; then echo "no"
    else echo "yes"; fi
  fi
}

# BINDING gate: orchestrator runs the acceptance command and trusts its exit code.
run_acceptance_gate() {
  local i="$1"
  if [ -z "$ACCEPT_CMD" ]; then
    local self; self="$(acceptance_self_report)"
    printf '  gate(SELF-REPORTED, unverified — pass -c "<cmd>" to make this binding): %s\n' "$self" >&2
    [ "$self" = "yes" ] && return 0 || return 1
  fi
  printf '  running acceptance command: %s\n' "$ACCEPT_CMD" >&2
  ( cd "$TARGET" && eval "$ACCEPT_CMD" ) >"$LOOP_DIR/accept-run-$i.log" 2>&1
  local rc=$?
  printf '  acceptance command exit=%s\n' "$rc" >&2
  return "$rc"
}

# Per-iteration review by a different-model reviewer where possible.
run_review() {
  local i="$1" who; who="$(resolve_reviewer)"
  local out="$LOOP_DIR/review-$i.md"
  local prompt="Review ONLY the iteration-$i changes. Check: correctness, drift from the spec (${SPEC:-repo intent}), violations of the anti-requirements${ANTI:+ in $ANTI}, security issues, and any acceptance criterion in .loop/acceptance.json marked pass without a real proving check (reject self-congratulatory passes). Be blunt; list must-fix items first."
  printf '  reviewer: %s\n' "$who" >&2
  if [ "$who" = "gemini" ]; then
    { git -C "$TARGET" --no-pager diff; git -C "$TARGET" --no-pager diff --cached; } 2>/dev/null \
      | run_with_timeout "$REVIEW_TIMEOUT" gemini --approval-mode plan -p "$prompt" \
        >"$out" 2>"$LOOP_DIR/review-$i.err" \
      && return 0
    printf '  (gemini review unavailable; falling back to codex)\n' >&2
  fi
  codex exec --full-auto ${model_flag[@]+"${model_flag[@]}"} --cd "$TARGET" \
    "$prompt Write your findings to .loop/review-$i.md." \
    >"$LOOP_DIR/review-$i.log" 2>&1 || true
}

gate_desc="codex self-report (UNVERIFIED)"
[ -n "$ACCEPT_CMD" ] && gate_desc="orchestrator runs: $ACCEPT_CMD"
printf '== ship-pipeline loop ==\n target=%s\n spec=%s\n rubric=%s\n max=%s  rubric-target=%s%% (advisory)\n gate=%s\n reviewer=%s\n\n' \
  "$TARGET" "${SPEC:-<none>}" "$RUBRIC" "$MAX_ITERS" "$THRESHOLD" "$gate_desc" "$(resolve_reviewer)"

[ -z "$ACCEPT_CMD" ] && printf 'WARNING: no -c acceptance command — the gate is codex self-reported and gameable. Pass -c "<cmd>" (e.g. "npm test") to make it binding.\n\n' >&2

anti_block=""
[ -n "$ANTI" ] && [ -f "$ANTI" ] && anti_block="Honor the anti-requirements (hard do-NOTs) in: $ANTI"

i=1
while [ "$i" -le "$MAX_ITERS" ]; do
  printf '\n--- iteration %s/%s ---\n' "$i" "$MAX_ITERS"

  # 1) implement + 2) write advisory acceptance.json + advisory score.json
  codex exec --full-auto ${model_flag[@]+"${model_flag[@]}"} --cd "$TARGET" "You are in ship-pipeline build loop iteration $i/$MAX_ITERS.
Spec (source of acceptance criteria): ${SPEC:-(infer from repo + .loop logs)}. Advisory quality rubric: $RUBRIC.
$anti_block
Do: (1) implement the single highest-value next increment toward the spec; keep changes focused.
(2) Run the project's real tests/build, and verify each acceptance criterion from the spec by an
EXECUTABLE check or observable behavior — not opinion. Write ONLY JSON to .loop/acceptance.json:
{\"iteration\": $i, \"acceptance\": {\"<criterion>\": \"pass\"|\"fail\", ..}, \"blocking_failures\": [\"<criterion>\", ..], \"notes\": \"..\"}.
A criterion is \"pass\" ONLY if a command/test/observation proves it. NOTE: the orchestrator independently
re-runs the real acceptance command as the binding gate, so do not fake passes.
(3) Separately, score the build against EVERY rubric criterion (weighted 0-100) and write ONLY JSON to
.loop/score.json: {\"iteration\": $i, \"score\": <weighted_total_0_100>, \"per_criterion\": {..}, \"notes\": \"..\", \"next\": \"..\"}.
The rubric score is advisory. Never run destructive operations against real/production data; use seeded/throwaway data only." \
    2>&1 | tee "$LOOP_DIR/iter-$i.log"

  # 3) independent review (different model than the builder where possible)
  run_review "$i"

  # 4) BINDING gate: orchestrator runs the real acceptance command
  score="$(read_score)"; score="${score:-0}"
  if run_acceptance_gate "$i"; then
    printf '\nPASS: acceptance gate green after %s iteration(s) (advisory rubric %s).\n' "$i" "$score"
    printf 'Artifacts in %s (acceptance.json, accept-run-*.log, score.json, iter-*.log, review-*.md). Fill the rubric HTML and commit.\n' "$LOOP_DIR"
    exit 0
  fi
  printf 'iteration %s: gate=fail | advisory rubric score %s (target %s)\n' "$i" "$score" "$THRESHOLD"

  i=$((i + 1))
done

printf '\nSTOP: hit max iterations (%s) without the acceptance gate passing. Last advisory score: %s.\n' "$MAX_ITERS" "${score:-0}"
printf 'Check %s/accept-run-*.log + acceptance.json + review-*.md; raise max-iters, adjust the spec, or escalate to claude-council.\n' "$LOOP_DIR"
exit 2
