#!/usr/bin/env bash
# deep-research web search helper.
# Uses EXA_API_KEY, else PERPLEXITY_API_KEY; otherwise instructs you to use the
# agent's native web search. Builds the JSON payload with python3 so the query
# is escaped safely. Prints raw JSON to stdout.
#
# Usage: search.sh "your query"   [num_results, default 8]
set -uo pipefail

QUERY="${1:-}"
NUM="${2:-8}"
[ -z "$QUERY" ] && { echo "usage: search.sh \"<query>\" [num_results]" >&2; exit 2; }
command -v curl >/dev/null 2>&1 || { echo "search.sh: curl required" >&2; exit 2; }

json() { python3 -c 'import json,sys; print(json.dumps(json.loads(sys.argv[1])|{k:v for k,v in [a.split("=",1) for a in sys.argv[2:]]}))' "$@" 2>/dev/null; }

if [ -n "${EXA_API_KEY:-}" ]; then
  payload=$(python3 -c 'import json,sys; print(json.dumps({"query": sys.argv[1], "numResults": int(sys.argv[2]), "contents": {"text": True}}))' "$QUERY" "$NUM")
  curl -s https://api.exa.ai/search \
    -H "x-api-key: $EXA_API_KEY" -H 'Content-Type: application/json' \
    -d "$payload"
elif [ -n "${PERPLEXITY_API_KEY:-}" ]; then
  payload=$(python3 -c 'import json,sys; print(json.dumps({"model":"sonar","messages":[{"role":"user","content":sys.argv[1]}]}))' "$QUERY")
  curl -s https://api.perplexity.ai/chat/completions \
    -H "Authorization: Bearer $PERPLEXITY_API_KEY" -H 'Content-Type: application/json' \
    -d "$payload"
else
  echo "NO_SEARCH_KEY: set EXA_API_KEY or PERPLEXITY_API_KEY to use this helper," >&2
  echo "or use the agent's native web search (WebSearch/WebFetch, Warp web tools, or context7 for docs)." >&2
  exit 3
fi
