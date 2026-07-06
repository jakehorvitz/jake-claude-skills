#!/bin/bash
# Auto-Apply Job Engine CLI
# Wraps ~/projects/job-apply-agent (JobLaunch)
#
# Usage:
#   ./run.sh run <slug>           # Run a round for one person
#   ./run.sh run                  # Run for everyone
#   ./run.sh dry <slug>           # Dry run (emails Jake, no ledger)
#   ./run.sh onboard <slug>       # Create new person scaffold
#   ./run.sh status               # Show all people and last run

set -e

JLA_DIR="${JLA_DIR:-$HOME/projects/job-apply-agent}"

if [ ! -d "$JLA_DIR" ]; then
    echo "ERROR: JobLaunch not found at $JLA_DIR"
    echo "Clone or set JLA_DIR environment variable"
    exit 1
fi

cd "$JLA_DIR"

# Activate venv if it exists
if [ -f ".venv/bin/activate" ]; then
    source .venv/bin/activate
fi

case "${1:-help}" in
    run)
        SLUG="${2:-}"
        if [ -n "$SLUG" ]; then
            echo "Running round for: $SLUG"
            python run_round.py "$SLUG"
        else
            echo "Running round for all people..."
            python run_round.py
        fi
        ;;
    
    dry)
        SLUG="${2:?Usage: ./run.sh dry <slug>}"
        echo "Dry run for: $SLUG (emails Jake, no ledger write)"
        JLA_DRY_RUN=1 python run_round.py "$SLUG"
        ;;
    
    nodiscovery)
        SLUG="${2:?Usage: ./run.sh nodiscovery <slug>}"
        echo "Running without auto-discovery for: $SLUG"
        JLA_NO_DISCOVERY=1 python run_round.py "$SLUG"
        ;;
    
    onboard)
        SLUG="${2:?Usage: ./run.sh onboard <slug>}"
        echo "Creating scaffold for: $SLUG"
        mkdir -p "people/$SLUG/queue"
        cat > "people/$SLUG/profile.json" << 'EOF'
{
  "slug": "SLUG",
  "name": "Full Name",
  "email": "email@example.com",
  "location": "90049",
  "radius": 18,
  "remote_ok": true,
  "area_note": "e.g. Downtown LA to Santa Monica, plus online/virtual",
  "score_target": 85,
  "max_new_per_round": 5,
  "queries": [
    "tutor OR \"test prep\" OR \"online tutor\"",
    "barista OR \"sales associate\" OR \"front desk\""
  ],
  "notes": ""
}
EOF
        sed -i '' "s/SLUG/$SLUG/g" "people/$SLUG/profile.json" 2>/dev/null || sed -i "s/SLUG/$SLUG/g" "people/$SLUG/profile.json"
        
        echo "Created: people/$SLUG/"
        echo ""
        echo "Next steps:"
        echo "1. Edit people/$SLUG/profile.json with their details"
        echo "2. Add resume-source.md (their actual resume)"
        echo "3. Add voice.md (from 2-4 of their real cover letters)"
        echo "4. Add constraints.md (hard facts, what NOT to invent)"
        echo "5. Run: ./run.sh run $SLUG"
        ;;
    
    status)
        echo "JobLaunch Status"
        echo "================"
        echo ""
        for person_dir in people/*/; do
            if [ -f "$person_dir/profile.json" ]; then
                slug=$(basename "$person_dir")
                name=$(python3 -c "import json; print(json.load(open('$person_dir/profile.json'))['name'])" 2>/dev/null || echo "Unknown")
                sent=$(python3 -c "import json; print(len(json.load(open('$person_dir/sent_jobs.json'))))" 2>/dev/null || echo "0")
                queue=$(ls -1 "$person_dir/queue/" 2>/dev/null | wc -l | tr -d ' ')
                echo "  $slug ($name): $sent sent, $queue queued"
            fi
        done
        ;;
    
    queue)
        SLUG="${2:?Usage: ./run.sh queue <slug>}"
        echo "Queue for $SLUG:"
        ls -1 "people/$SLUG/queue/" 2>/dev/null || echo "  (empty)"
        ;;
    
    help|*)
        echo "Auto-Apply Job Engine CLI"
        echo ""
        echo "Commands:"
        echo "  run [slug]              Run a round (all people if no slug)"
        echo "  dry <slug>              Dry run - emails Jake, no ledger"
        echo "  nodiscovery <slug>      Run without auto Indeed discovery"
        echo "  onboard <slug>          Create new person scaffold"
        echo "  status                  Show all people and job counts"
        echo "  queue <slug>            Show queued jobs for a person"
        echo ""
        echo "Engine path: $JLA_DIR"
        ;;
esac
