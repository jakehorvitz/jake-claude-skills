#!/usr/bin/env bash
#
# bones.sh — enforced-orchestration state machine for the 9.5 ship-pipeline.
#
# Where the ship-pipeline SKILL.md describes the gates in prose (an agent might
# skip one), bones.sh ENFORCES them: it tracks the current stage in
# .bones/state.json and REFUSES to advance past a gate until that gate is
# satisfied.
#
# Gate types:
#   owner  — Jake's call. Needs his VERBATIM words recorded via `approve -q "<quote>"`.
#            In strict mode (init -H) it additionally requires a real TTY, i.e.
#            Jake runs the approve himself — an agent shell cannot satisfy it.
#   agent  — agent judgment. Needs a substantive note (evidence file(s) via -e
#            strongly encouraged; warned when missing on evidence-heavy stages).
#   auto   — machine-verified. Only `bones build` + loop.sh exit 0 opens it.
#   step   — no approval; `next` advances and records the step.
#
# The 10 stages:
#   1  brainstorm        [agent]  prompt interrogation done, prompt tightened
#   2  kill-or-commit    [owner]  Jake cleared the brutal <=30-min check (or killed it)
#   3  spec              [owner]  Jake signed off the HTML spec
#   4  council           [agent]  council verdict or second-pass critique recorded
#   5  build-loop        [AUTO]   loop.sh acceptance gate exited 0 (run `bones build`)
#   6  review-security   [agent]  adversarial review done + security gate cleared/NA
#   7  staging           [agent]  staging e2e + click + competitor green BEFORE promote
#   8  promote           [owner]  Jake's explicit go for production + smoke test green
#   9  present           [step]   presented to the user
#   10 operate           [owner]  Jake's operate/learn decision (double-down/park/kill)
#
# Usage:
#   bones.sh init  -t <target_dir> [-n <name>] [-H] [-f]
#   bones.sh status
#   bones.sh approve [-q "<verbatim owner quote>"] [-e <evidence_file>]... "<note>"
#   bones.sh build  [loop.sh args...]   # stage 5 only: runs ship-pipeline loop.sh
#   bones.sh next                       # advance one stage IF the current gate is satisfied
#   bones.sh back -s <stage_n> -r "<reason>"   # regress (archives cleared gates, keeps audit)
#   bones.sh note "<text>"              # append an observation to the journal
#   bones.sh log                        # full audit trail (gates + archive + journal)
#   bones.sh reset [-f]                 # delete .bones state
#
set -uo pipefail

LOOP_SH="${BONES_LOOP_SH:-$HOME/.claude/skills/ship-pipeline/scripts/loop.sh}"

STAGE_KEYS=(brainstorm kill-or-commit spec council build-loop review-security staging promote present operate)
STAGE_TITLES=(
  "Brainstorm + prompt interrogation"
  "Kill-or-commit"
  "Spec sign-off"
  "Council / second-pass critique"
  "Build loop (acceptance gate)"
  "Adversarial review + security"
  "Staging validation"
  "Promote + production smoke test"
  "Present"
  "Operate + learn"
)
# gate type per stage: owner | agent | auto | step (see header)
STAGE_GATE=(agent owner owner agent auto agent agent owner step owner)
# stages where approving without -e evidence draws a loud warning
EVIDENCE_STAGES=" 3 6 7 "
NSTAGES=${#STAGE_KEYS[@]}

die() { printf 'bones: %s\n' "$1" >&2; exit 1; }
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# Locate .bones by walking up from CWD (so subcommands work anywhere in the target).
find_bones() {
  local d="$PWD"
  while [ "$d" != "/" ]; do
    [ -d "$d/.bones" ] && { printf '%s\n' "$d/.bones"; return 0; }
    d="$(dirname "$d")"
  done
  return 1
}

json_get() { # json_get <file> <key>
  if command -v jq >/dev/null 2>&1; then
    jq -r --arg k "$2" '.[$k] // empty' "$1" 2>/dev/null
  else
    grep -oE "\"$2\"[[:space:]]*:[[:space:]]*\"?[^,\"}]*\"?" "$1" 2>/dev/null \
      | head -1 | sed -E "s/.*:[[:space:]]*//; s/^\"//; s/\"$//"
  fi
}

write_state() { # write_state <dir> <name> <target> <stage> <created> <strict>
  printf '{\n  "name": "%s",\n  "target": "%s",\n  "stage": %s,\n  "created": "%s",\n  "updated": "%s",\n  "strict": %s\n}\n' \
    "$2" "$3" "$4" "$5" "$(now)" "${6:-false}" > "$1/state.json"
}

state_get() { json_get "$BONES_DIR/state.json" "$1"; }

journal() { printf '%s | %s | %s\n' "$(now)" "$1" "$2" >> "$BONES_DIR/journal.log"; }

gate_file() { printf '%s/gates/%s-%s.ok\n' "$BONES_DIR" "$1" "${STAGE_KEYS[$(( $1 - 1 ))]}"; }
gate_satisfied() { [ -f "$(gate_file "$1")" ]; }

sha_of() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
  else echo "sha-unavailable"; fi
}

stage_line() { # stage_line <n> <current>
  local n="$1" cur="$2" mark key title extra=""
  key="${STAGE_KEYS[$((n-1))]}"; title="${STAGE_TITLES[$((n-1))]}"
  if [ "$n" -lt "$cur" ] || gate_satisfied "$n"; then
    mark="✓"
    if [ -f "$(gate_file "$n")" ]; then
      extra="$(head -1 "$(gate_file "$n")" | cut -d'|' -f4- | sed -E 's/^ +//' | cut -c1-56)"
      [ -n "$extra" ] && extra="  — ${extra}"
    fi
  elif [ "$n" -eq "$cur" ]; then mark="▶"
  else mark="·"; fi
  printf '  %s  %s. %-32s [%s]%s\n' "$mark" "$n" "$title" "${STAGE_GATE[$((n-1))]}" "$extra"
}

# --- subcommands -----------------------------------------------------------

cmd_init() {
  local target="" name="" force=0 strict=false
  while getopts ":t:n:fH" o; do case "$o" in
    t) target="$OPTARG" ;; n) name="$OPTARG" ;; f) force=1 ;; H) strict=true ;;
    :) die "-$OPTARG needs an argument" ;; \?) die "unknown flag -$OPTARG" ;;
  esac; done
  [ -n "$target" ] || die "init needs -t <target_dir>"
  [ -d "$target" ] || die "target dir not found: $target"
  target="$(cd "$target" && pwd)"
  [ -z "$name" ] && name="$(basename "$target")"
  local dir="$target/.bones"
  if [ -d "$dir" ] && [ "$force" -ne 1 ]; then
    die "already initialized at $dir (use 'init -f' to reset, or 'status')"
  fi
  rm -rf "$dir"; mkdir -p "$dir/gates"
  write_state "$dir" "$name" "$target" 1 "$(now)" "$strict"
  BONES_DIR="$dir"
  journal init "pipeline \"$name\" initialized (strict=$strict)"
  printf 'bones: initialized pipeline "%s" at %s (strict=%s)\n\n' "$name" "$dir" "$strict"
  cmd_status
}

cmd_status() {
  BONES_DIR="${BONES_DIR:-$(find_bones)}" || die "no .bones here — run 'bones init -t <dir>' first"
  local cur name target strict
  cur="$(state_get stage)"; name="$(state_get name)"; target="$(state_get target)"; strict="$(state_get strict)"
  printf '== bones pipeline: %s ==\n target=%s  strict=%s\n' "$name" "$target" "${strict:-false}"
  if [ "$cur" -gt "$NSTAGES" ] 2>/dev/null; then
    printf ' status: ALL STAGES COMPLETE ✓\n\n'
    local n=1; while [ "$n" -le "$NSTAGES" ]; do stage_line "$n" "$((NSTAGES+1))"; n=$((n+1)); done
    return 0
  fi
  printf ' stage: %s/%s — %s\n\n' "$cur" "$NSTAGES" "${STAGE_TITLES[$((cur-1))]}"
  local n=1; while [ "$n" -le "$NSTAGES" ]; do stage_line "$n" "$cur"; n=$((n+1)); done
  printf '\n'
  local gt="${STAGE_GATE[$((cur-1))]}"
  if gate_satisfied "$cur"; then
    printf 'current gate satisfied ✓ — run `bones next` to advance.\n'
  else
    case "$gt" in
      owner) printf 'GATE OPEN [owner] — this is JAKE'\''S call. Do stage %s, ask him, then record his\n  verbatim words: `bones approve -q "<his exact words>" "<note>"`.\n  No quote = no approval. If he'\''s unreachable, the gate stays open.\n' "$cur" ;;
      agent) printf 'GATE OPEN [agent] — do stage %s, then record a substantive note (+ evidence):\n  `bones approve [-e <file>]... "<what was done and verified>"`.\n' "$cur" ;;
      auto)  printf 'GATE OPEN [auto] — machine-verified. Run `bones build -c "<acceptance_cmd>" -s <spec> [...]`;\n  it passes only on loop.sh exit 0.\n' ;;
      step)  printf 'STEP — do stage %s, then `bones next` (no approval needed).\n' "$cur" ;;
    esac
  fi
}

cmd_approve() {
  BONES_DIR="$(find_bones)" || die "no .bones here — run 'bones init' first"
  local cur quote="" evidence=() strict
  cur="$(state_get stage)"; strict="$(state_get strict)"
  [ "$cur" -le "$NSTAGES" ] 2>/dev/null || die "pipeline already complete"
  local gt="${STAGE_GATE[$((cur-1))]}"
  case "$gt" in
    auto) die "stage $cur is machine-verified — run 'bones build', you cannot approve past the build gate" ;;
    step) die "stage $cur is a step, not a gate — just run 'bones next'" ;;
  esac

  while getopts ":q:e:" o; do case "$o" in
    q) quote="$OPTARG" ;;
    e) evidence+=("$OPTARG") ;;
    :) die "-$OPTARG needs an argument" ;; \?) die "unknown flag -$OPTARG" ;;
  esac; done
  shift $((OPTIND-1))
  local note="${*:-}"

  # A gate record must say something. "approved" says nothing.
  case "$(printf '%s' "$note" | tr '[:upper:]' '[:lower:]')" in
    ""|approved|approve|ok|done|lgtm|yes)
      die "note too thin — record WHAT was decided/verified, not just that it was" ;;
  esac

  if [ "$gt" = "owner" ]; then
    if [ "$strict" = "true" ] && [ ! -t 0 ]; then
      die "STRICT MODE: stage $cur is an owner gate — Jake must run this approve himself from a real terminal. An agent shell cannot satisfy it."
    fi
    [ -n "$quote" ] || die "stage $cur is an OWNER gate — it needs Jake's verbatim words: approve -q \"<his exact words>\" \"<note>\". Ask him; do not paraphrase or infer."
  fi

  # Evidence: every -e must exist; record path + sha256.
  local ev_lines=""
  if [ ${#evidence[@]} -gt 0 ]; then
    local f
    for f in "${evidence[@]}"; do
      [ -e "$f" ] || die "evidence file not found: $f"
      ev_lines="${ev_lines}evidence: $f (sha256:$(sha_of "$f"))
"
    done
  elif printf '%s' "$EVIDENCE_STAGES" | grep -q " $cur "; then
    printf 'bones: WARNING — stage %s usually has artifacts (spec/review/staging logs). Approving with no -e evidence weakens the audit trail.\n' "$cur" >&2
  fi

  local gf; gf="$(gate_file "$cur")"
  {
    printf '%s | %s | %s | %s\n' "$(now)" "${STAGE_KEYS[$((cur-1))]}" "$gt" "$note"
    [ -n "$quote" ] && printf 'owner-quote: "%s"\n' "$quote"
    [ -n "$ev_lines" ] && printf '%s' "$ev_lines"
  } > "$gf"
  journal approve "stage $cur (${STAGE_KEYS[$((cur-1))]}) — $note"
  printf 'bones: gate %s. %s approved — "%s"\n' "$cur" "${STAGE_TITLES[$((cur-1))]}" "$note"
  [ -n "$quote" ] && printf '       owner quote on record: "%s"\n' "$quote"
  printf 'run `bones next` to advance.\n'
}

cmd_build() {
  BONES_DIR="$(find_bones)" || die "no .bones here — run 'bones init' first"
  local cur target
  cur="$(state_get stage)"; target="$(state_get target)"
  local build_idx=5
  [ "$cur" -eq "$build_idx" ] || die "build is only valid at stage 5 (build-loop); you are at stage $cur. Advance to it first."
  [ -x "$LOOP_SH" ] || [ -f "$LOOP_SH" ] || die "loop.sh not found at $LOOP_SH (set BONES_LOOP_SH to override)"
  printf 'bones: running build loop (ship-pipeline loop.sh) — gate passes only on exit 0...\n\n'
  if bash "$LOOP_SH" -t "$target" "$@"; then
    printf '%s | build-loop | auto | loop.sh exit 0 (machine-verified; args: %s)\n' "$(now)" "$*" > "$(gate_file "$build_idx")"
    journal build "loop.sh exit 0 (args: $*)"
    printf '\nbones: build gate PASSED (verified by loop.sh exit 0). Run `bones next`.\n'
  else
    local rc=$?
    journal build "loop.sh exit $rc — gate stays closed"
    printf '\nbones: build gate NOT passed (loop.sh exit %s). Gate stays closed; fix and re-run `bones build`.\n' "$rc"
    return "$rc"
  fi
}

cmd_next() {
  BONES_DIR="$(find_bones)" || die "no .bones here — run 'bones init' first"
  local cur name target created strict
  cur="$(state_get stage)"; name="$(state_get name)"
  target="$(state_get target)"; created="$(state_get created)"; strict="$(state_get strict)"
  [ "$cur" -le "$NSTAGES" ] 2>/dev/null || die "pipeline already complete"
  local gt="${STAGE_GATE[$((cur-1))]}"
  if [ "$gt" = "step" ]; then
    # steps advance freely, but still leave an audit record
    printf '%s | %s | step | step completed\n' "$(now)" "${STAGE_KEYS[$((cur-1))]}" > "$(gate_file "$cur")"
    journal step "stage $cur (${STAGE_KEYS[$((cur-1))]}) completed"
  elif ! gate_satisfied "$cur"; then
    case "$gt" in
      auto)  die "GATE CLOSED: stage $cur (build-loop) not verified. Run 'bones build ...' until loop.sh exits 0." ;;
      owner) die "GATE CLOSED: stage $cur (${STAGE_TITLES[$((cur-1))]}) is JAKE'S call. Ask him, then: bones approve -q \"<his exact words>\" \"<note>\"" ;;
      *)     die "GATE CLOSED: stage $cur (${STAGE_TITLES[$((cur-1))]}) needs sign-off. Run: bones approve \"<note>\"" ;;
    esac
  fi
  local nxt=$((cur+1))
  write_state "$BONES_DIR" "$name" "$target" "$nxt" "$created" "$strict"
  if [ "$nxt" -gt "$NSTAGES" ]; then
    journal done "all 10 stages complete"
    printf 'bones: stage %s complete. 🎉 ALL STAGES DONE — pipeline shipped & gated end to end.\n' "$cur"
  else
    printf 'bones: advanced to stage %s/%s — %s\n\n' "$nxt" "$NSTAGES" "${STAGE_TITLES[$((nxt-1))]}"
    cmd_status
  fi
}

cmd_back() {
  BONES_DIR="$(find_bones)" || die "no .bones here — run 'bones init' first"
  local to="" reason=""
  while getopts ":s:r:" o; do case "$o" in
    s) to="$OPTARG" ;; r) reason="$OPTARG" ;;
    :) die "-$OPTARG needs an argument" ;; \?) die "unknown flag -$OPTARG" ;;
  esac; done
  case "$to" in (''|*[!0-9]*) die "back needs -s <stage_number> to return to" ;; esac
  [ -n "$reason" ] || die "back needs -r \"<reason>\" — regressions are part of the audit trail"
  local cur name target created strict
  cur="$(state_get stage)"; name="$(state_get name)"
  target="$(state_get target)"; created="$(state_get created)"; strict="$(state_get strict)"
  [ "$to" -ge 1 ] && [ "$to" -le "$NSTAGES" ] || die "stage must be 1..$NSTAGES"
  [ "$to" -le "$cur" ] || die "back only goes backward (you are at stage $cur); use gates + next to go forward"
  # Archive (don't delete) every gate record from the target stage on — audit trail survives.
  local arch="$BONES_DIR/gates/archive/$(now | tr ':' '-')-back-to-$to"
  local n="$to" moved=0
  while [ "$n" -le "$NSTAGES" ]; do
    if [ -f "$(gate_file "$n")" ]; then
      mkdir -p "$arch"; mv "$(gate_file "$n")" "$arch/"; moved=$((moved+1))
    fi
    n=$((n+1))
  done
  write_state "$BONES_DIR" "$name" "$target" "$to" "$created" "$strict"
  journal back "regressed stage $cur -> $to ($moved gate record(s) archived): $reason"
  printf 'bones: went back to stage %s — %s (archived %s gate record(s); reason on the journal)\n\n' "$to" "${STAGE_TITLES[$((to-1))]}" "$moved"
  cmd_status
}

cmd_note() {
  BONES_DIR="$(find_bones)" || die "no .bones here — run 'bones init' first"
  local text="${*:-}"
  [ -n "$text" ] || die "note needs text"
  journal note "$text"
  printf 'bones: noted.\n'
}

cmd_log() {
  BONES_DIR="$(find_bones)" || die "no .bones here — run 'bones init' first"
  printf '== bones audit trail: %s ==\n\n-- gate records --\n' "$(state_get name)"
  local n=1 gf
  while [ "$n" -le "$NSTAGES" ]; do
    gf="$(gate_file "$n")"
    if [ -f "$gf" ]; then printf '[stage %s]\n' "$n"; sed 's/^/  /' "$gf"; fi
    n=$((n+1))
  done
  if [ -d "$BONES_DIR/gates/archive" ]; then
    printf '\n-- archived (superseded by back) --\n'
    find "$BONES_DIR/gates/archive" -type f -name '*.ok' | sort | while IFS= read -r f; do
      printf '[%s]\n' "${f#"$BONES_DIR"/gates/archive/}"; sed 's/^/  /' "$f"
    done
  fi
  if [ -f "$BONES_DIR/journal.log" ]; then
    printf '\n-- journal --\n'; sed 's/^/  /' "$BONES_DIR/journal.log"
  fi
}

cmd_reset() {
  BONES_DIR="$(find_bones)" || die "no .bones here"
  local force=0; [ "${1:-}" = "-f" ] && force=1
  if [ "$force" -ne 1 ]; then die "this deletes $BONES_DIR — re-run 'bones reset -f' to confirm"; fi
  rm -rf "$BONES_DIR"; printf 'bones: reset (removed %s)\n' "$BONES_DIR"
}

# --- dispatch --------------------------------------------------------------
BONES_DIR="${BONES_DIR:-}"
sub="${1:-status}"; shift || true
case "$sub" in
  init)    cmd_init "$@" ;;
  status)  cmd_status ;;
  approve) cmd_approve "$@" ;;
  build)   cmd_build "$@" ;;
  next)    cmd_next ;;
  back)    cmd_back "$@" ;;
  note)    cmd_note "$@" ;;
  log)     cmd_log ;;
  reset)   cmd_reset "$@" ;;
  -h|--help|help) grep '^#' "$0" | sed 's/^# \{0,1\}//' ;;
  *) die "unknown subcommand: $sub (try: init status approve build next back note log reset)" ;;
esac
