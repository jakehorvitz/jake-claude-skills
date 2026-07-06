---
name: graphify
description: "Turn any folder (code, docs, papers, images, videos) into a navigable knowledge graph. Use when user asks about a codebase, documents, or project content — especially if graphify-out/ exists. Triggers: /graphify, 'build a knowledge graph', 'graph this codebase', 'what's in this project'."
trigger: /graphify
scripts: ["run.py"]
---
# graphify — folder to knowledge graph

Converts any folder into a queryable knowledge graph with community detection, interactive HTML viz, and a plain-language report. Script does 90% of work; AI handles reasoning-heavy parts.

## Usage
```
./run.py <path>                    # full pipeline
./run.py <path> --update           # incremental (only changed files)
./run.py <path> --mode deep        # thorough extraction
./run.py query "<question>"        # query the graph
./run.py path "<A>" "<B>"          # shortest path
./run.py explain "<node>"          # explain a node
```

## Inputs
- Path to folder (default: current directory)
- Flags: --update, --mode deep, --directed, --obsidian, --neo4j, --svg

## Outputs
- `graphify-out/graph.html` — interactive visualization
- `graphify-out/GRAPH_REPORT.md` — audit report with god nodes, surprises, questions
- `graphify-out/graph.json` — raw graph data

## AI Handles These (script signals when needed)

### 1. Large corpus decision (exit code 2)
Script detects >200 files or >2M words → ask user which subfolder to run on.

### 2. Semantic extraction dispatch (exit code 3)
Script outputs `{"needs_semantic_extraction": true, ...}` with list of uncached files.
AI must dispatch subagents to extract semantic content from docs/papers/images.
Each subagent gets ~20 files, outputs to `graphify-out/.graphify_chunk_NN.json`.
After all chunks complete, run `./run.py --continue-from-semantic`.

Subagent prompt template (in SKILL.md.bak for full version):
- Extract nodes (concepts, entities) and edges (relationships)
- Mark confidence: EXTRACTED (explicit), INFERRED (reasonable), AMBIGUOUS (uncertain)
- Output JSON with nodes, edges, hyperedges

### 3. Community labeling
After build completes, read `graphify-out/.graphify_analysis.json`.
For each community, examine node labels → write 2-5 word name (e.g., "Attention Mechanism", "Data Loading").
Call `update_report_with_labels()` function in run.py with the labels dict.

### 4. Guided exploration
After reporting, pick the most interesting suggested question and offer to trace it.
Use `/graphify query` to answer, citing source_locations.
End each answer with a natural follow-up to make it feel like navigation.

### 5. Transcription (video/audio files)
If detect finds video files, AI writes a domain hint for Whisper based on detected concepts.
Run transcription before semantic extraction.

## Edge Cases
- **Empty graph** → extraction failed or binary-only corpus. Tell user.
- **GitHub URL** → clone first: `graphify clone <url>`, then run on local path.
- **Multiple repos** → clone each, run pipeline, merge with `graphify merge-graphs`.
- **Code-only changes** (--update) → skip semantic extraction, just AST.

## Honesty Rules
- Never invent edges. If unsure, mark AMBIGUOUS.
- Never skip the large corpus warning.
- Always show token cost in report.
- Never run HTML viz on >5000 nodes without warning.
