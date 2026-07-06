#!/usr/bin/env python3
"""
Graphify CLI wrapper - converts any folder to a knowledge graph.

Usage:
    ./run.py <path>                    # full pipeline
    ./run.py <path> --update           # incremental update
    ./run.py <path> --mode deep        # thorough extraction
    ./run.py query "<question>"        # query the graph
    ./run.py path "<A>" "<B>"          # shortest path
    ./run.py explain "<node>"          # explain a node
    ./run.py add <url>                 # add URL to corpus

AI handles: community labeling, guided exploration, edge case decisions.
"""
import sys
import json
import argparse
import subprocess
from pathlib import Path
from typing import Optional

OUT_DIR = Path("graphify-out")
PYTHON_FILE = OUT_DIR / ".graphify_python"

def get_python() -> str:
    """Resolve the correct Python interpreter."""
    if PYTHON_FILE.exists():
        return PYTHON_FILE.read_text().strip()
    
    # Try to find graphify's Python
    result = subprocess.run(["which", "graphify"], capture_output=True, text=True)
    if result.returncode == 0:
        graphify_bin = result.stdout.strip()
        with open(graphify_bin) as f:
            shebang = f.readline().strip().lstrip("#!")
            if shebang and all(c.isalnum() or c in "/_.-" for c in shebang):
                # Verify it has graphify
                check = subprocess.run([shebang, "-c", "import graphify"], capture_output=True)
                if check.returncode == 0:
                    OUT_DIR.mkdir(exist_ok=True)
                    PYTHON_FILE.write_text(shebang)
                    return shebang
    
    # Fallback to python3
    OUT_DIR.mkdir(exist_ok=True)
    PYTHON_FILE.write_text("python3")
    return "python3"

def ensure_installed(python: str):
    """Ensure graphify package is installed."""
    check = subprocess.run([python, "-c", "import graphify"], capture_output=True)
    if check.returncode != 0:
        print("Installing graphifyy...")
        subprocess.run([python, "-m", "pip", "install", "graphifyy", "-q"], check=True)

def run_python(python: str, code: str) -> subprocess.CompletedProcess:
    """Run Python code and return result."""
    return subprocess.run([python, "-c", code], capture_output=True, text=True)

def detect(python: str, input_path: Path) -> dict:
    """Detect files in the input path."""
    code = f'''
import json
from graphify.detect import detect
from pathlib import Path
result = detect(Path("{input_path}"))
print(json.dumps(result))
'''
    result = run_python(python, code)
    if result.returncode != 0:
        print(f"Detection failed: {result.stderr}", file=sys.stderr)
        sys.exit(1)
    
    data = json.loads(result.stdout)
    (OUT_DIR / ".graphify_detect.json").write_text(json.dumps(data, indent=2))
    return data

def extract_ast(python: str) -> dict:
    """Extract AST from code files."""
    code = '''
import sys, json
from graphify.extract import collect_files, extract
from pathlib import Path

detect = json.loads(Path("graphify-out/.graphify_detect.json").read_text())
code_files = []
for f in detect.get("files", {}).get("code", []):
    code_files.extend(collect_files(Path(f)) if Path(f).is_dir() else [Path(f)])

if code_files:
    result = extract(code_files, cache_root=Path("."))
    Path("graphify-out/.graphify_ast.json").write_text(json.dumps(result, indent=2))
    print(json.dumps({"nodes": len(result["nodes"]), "edges": len(result["edges"])}))
else:
    Path("graphify-out/.graphify_ast.json").write_text(json.dumps({"nodes":[],"edges":[],"input_tokens":0,"output_tokens":0}))
    print(json.dumps({"nodes": 0, "edges": 0}))
'''
    result = run_python(python, code)
    if result.returncode != 0:
        print(f"AST extraction failed: {result.stderr}", file=sys.stderr)
        return {"nodes": 0, "edges": 0}
    return json.loads(result.stdout)

def check_semantic_cache(python: str) -> tuple[int, int]:
    """Check semantic extraction cache. Returns (cached, uncached) counts."""
    code = '''
import json
from graphify.cache import check_semantic_cache
from pathlib import Path

detect = json.loads(Path("graphify-out/.graphify_detect.json").read_text())
all_files = [f for files in detect["files"].values() for f in files]
cached_nodes, cached_edges, cached_hyperedges, uncached = check_semantic_cache(all_files)

if cached_nodes or cached_edges or cached_hyperedges:
    Path("graphify-out/.graphify_cached.json").write_text(json.dumps({
        "nodes": cached_nodes, "edges": cached_edges, "hyperedges": cached_hyperedges
    }))
Path("graphify-out/.graphify_uncached.txt").write_text("\\n".join(uncached))
print(json.dumps({"cached": len(all_files)-len(uncached), "uncached": len(uncached)}))
'''
    result = run_python(python, code)
    if result.returncode != 0:
        return 0, 0
    data = json.loads(result.stdout)
    return data["cached"], data["uncached"]

def merge_semantic_chunks(python: str):
    """Merge all semantic extraction chunks."""
    code = '''
import json, glob
from pathlib import Path

chunks = sorted(glob.glob("graphify-out/.graphify_chunk_*.json"))
all_nodes, all_edges, all_hyperedges = [], [], []
total_in, total_out = 0, 0
for c in chunks:
    d = json.loads(Path(c).read_text())
    all_nodes += d.get("nodes", [])
    all_edges += d.get("edges", [])
    all_hyperedges += d.get("hyperedges", [])
    total_in += d.get("input_tokens", 0)
    total_out += d.get("output_tokens", 0)
Path("graphify-out/.graphify_semantic_new.json").write_text(json.dumps({
    "nodes": all_nodes, "edges": all_edges, "hyperedges": all_hyperedges,
    "input_tokens": total_in, "output_tokens": total_out,
}, indent=2))
print(f"Merged {len(chunks)} chunks: {total_in:,} in / {total_out:,} out tokens")
'''
    run_python(python, code)

def merge_cached_and_new(python: str):
    """Merge cached and new semantic results."""
    code = '''
import json
from pathlib import Path

cached = json.loads(Path("graphify-out/.graphify_cached.json").read_text()) if Path("graphify-out/.graphify_cached.json").exists() else {"nodes":[],"edges":[],"hyperedges":[]}
new = json.loads(Path("graphify-out/.graphify_semantic_new.json").read_text()) if Path("graphify-out/.graphify_semantic_new.json").exists() else {"nodes":[],"edges":[],"hyperedges":[]}

all_nodes = cached["nodes"] + new.get("nodes", [])
all_edges = cached["edges"] + new.get("edges", [])
all_hyperedges = cached.get("hyperedges", []) + new.get("hyperedges", [])
seen = set()
deduped = []
for n in all_nodes:
    if n["id"] not in seen:
        seen.add(n["id"])
        deduped.append(n)

merged = {
    "nodes": deduped,
    "edges": all_edges,
    "hyperedges": all_hyperedges,
    "input_tokens": new.get("input_tokens", 0),
    "output_tokens": new.get("output_tokens", 0),
}
Path("graphify-out/.graphify_semantic.json").write_text(json.dumps(merged, indent=2))
print(f"Extraction complete - {len(deduped)} nodes, {len(all_edges)} edges")
'''
    run_python(python, code)

def merge_ast_and_semantic(python: str):
    """Merge AST and semantic extractions."""
    code = '''
import sys, json
from pathlib import Path

ast = json.loads(Path("graphify-out/.graphify_ast.json").read_text())
sem = json.loads(Path("graphify-out/.graphify_semantic.json").read_text()) if Path("graphify-out/.graphify_semantic.json").exists() else {"nodes":[],"edges":[],"hyperedges":[]}

seen = {n["id"] for n in ast["nodes"]}
merged_nodes = list(ast["nodes"])
for n in sem["nodes"]:
    if n["id"] not in seen:
        merged_nodes.append(n)
        seen.add(n["id"])

merged = {
    "nodes": merged_nodes,
    "edges": ast["edges"] + sem["edges"],
    "hyperedges": sem.get("hyperedges", []),
    "input_tokens": sem.get("input_tokens", 0),
    "output_tokens": sem.get("output_tokens", 0),
}
Path("graphify-out/.graphify_extract.json").write_text(json.dumps(merged, indent=2))
print(f"Merged: {len(merged_nodes)} nodes, {len(merged['edges'])} edges")
'''
    run_python(python, code)

def build_and_cluster(python: str, input_path: str, directed: bool = False):
    """Build graph, cluster, analyze, generate outputs."""
    directed_flag = "True" if directed else "False"
    code = f'''
import sys, json
from graphify.build import build_from_json
from graphify.cluster import cluster, score_all
from graphify.analyze import god_nodes, surprising_connections, suggest_questions
from graphify.report import generate
from graphify.export import to_json
from pathlib import Path

extraction = json.loads(Path("graphify-out/.graphify_extract.json").read_text())
detection = json.loads(Path("graphify-out/.graphify_detect.json").read_text())

G = build_from_json(extraction, directed={directed_flag})
communities = cluster(G)
cohesion = score_all(G, communities)
tokens = {{"input": extraction.get("input_tokens", 0), "output": extraction.get("output_tokens", 0)}}
gods = god_nodes(G)
surprises = surprising_connections(G, communities)
labels = {{cid: "Community " + str(cid) for cid in communities}}
questions = suggest_questions(G, communities, labels)

report = generate(G, communities, cohesion, labels, gods, surprises, detection, tokens, "{input_path}", suggested_questions=questions)
Path("graphify-out/GRAPH_REPORT.md").write_text(report)
to_json(G, communities, "graphify-out/graph.json")

analysis = {{
    "communities": {{str(k): v for k, v in communities.items()}},
    "cohesion": {{str(k): v for k, v in cohesion.items()}},
    "gods": gods,
    "surprises": surprises,
    "questions": questions,
}}
Path("graphify-out/.graphify_analysis.json").write_text(json.dumps(analysis, indent=2))

if G.number_of_nodes() == 0:
    print("ERROR: Graph is empty - extraction produced no nodes.")
    sys.exit(1)
print(f"Graph: {{G.number_of_nodes()}} nodes, {{G.number_of_edges()}} edges, {{len(communities)}} communities")
'''
    result = run_python(python, code)
    print(result.stdout)
    if result.returncode != 0:
        print(result.stderr, file=sys.stderr)
        sys.exit(1)

def update_report_with_labels(python: str, input_path: str, labels: dict):
    """Regenerate report with community labels."""
    labels_json = json.dumps(labels)
    code = f'''
import sys, json
from graphify.build import build_from_json
from graphify.cluster import score_all
from graphify.analyze import god_nodes, surprising_connections, suggest_questions
from graphify.report import generate
from pathlib import Path

extraction = json.loads(Path("graphify-out/.graphify_extract.json").read_text())
detection = json.loads(Path("graphify-out/.graphify_detect.json").read_text())
analysis = json.loads(Path("graphify-out/.graphify_analysis.json").read_text())

G = build_from_json(extraction)
communities = {{int(k): v for k, v in analysis["communities"].items()}}
cohesion = {{int(k): v for k, v in analysis["cohesion"].items()}}
tokens = {{"input": extraction.get("input_tokens", 0), "output": extraction.get("output_tokens", 0)}}

labels = {labels_json}
labels = {{int(k): v for k, v in labels.items()}}
questions = suggest_questions(G, communities, labels)

report = generate(G, communities, cohesion, labels, analysis["gods"], analysis["surprises"], detection, tokens, "{input_path}", suggested_questions=questions)
Path("graphify-out/GRAPH_REPORT.md").write_text(report)
Path("graphify-out/.graphify_labels.json").write_text(json.dumps({{str(k): v for k, v in labels.items()}}))
print("Report updated with community labels")
'''
    run_python(python, code)

def export_html(python: str):
    """Generate HTML visualization."""
    subprocess.run(["graphify", "export", "html"], check=False)

def export_obsidian(python: str, obsidian_dir: Optional[str] = None):
    """Generate Obsidian vault."""
    cmd = ["graphify", "export", "obsidian"]
    if obsidian_dir:
        cmd.extend(["--dir", obsidian_dir])
    subprocess.run(cmd, check=False)

def query_graph(python: str, question: str, dfs: bool = False, budget: int = 1500):
    """Query the graph."""
    mode = "--dfs" if dfs else ""
    subprocess.run(["graphify", "query", question, mode, "--budget", str(budget)], check=False)

def path_between(python: str, node_a: str, node_b: str):
    """Find shortest path between two nodes."""
    subprocess.run(["graphify", "path", node_a, node_b], check=False)

def explain_node(python: str, node: str):
    """Explain a node."""
    subprocess.run(["graphify", "explain", node], check=False)

def cleanup():
    """Clean up temp files."""
    for pattern in [
        ".graphify_detect.json", ".graphify_extract.json", ".graphify_ast.json",
        ".graphify_semantic.json", ".graphify_analysis.json", ".graphify_chunk_*.json",
        ".graphify_cached.json", ".graphify_uncached.txt", ".graphify_semantic_new.json",
        ".needs_update"
    ]:
        for f in OUT_DIR.glob(pattern):
            f.unlink()

def print_summary(detect_data: dict) -> str:
    """Print corpus summary."""
    files = detect_data.get("files", {})
    total = detect_data.get("total_files", 0)
    words = detect_data.get("total_words", 0)
    
    lines = [f"Corpus: {total} files · ~{words:,} words"]
    for ftype in ["code", "docs", "papers", "images", "video"]:
        count = len(files.get(ftype, []))
        if count > 0:
            lines.append(f"  {ftype}: {count} files")
    
    summary = "\n".join(lines)
    print(summary)
    return summary

def main():
    parser = argparse.ArgumentParser(description="Graphify: Turn any folder into a knowledge graph")
    parser.add_argument("input", nargs="?", default=".", help="Path to analyze or command")
    parser.add_argument("--mode", choices=["normal", "deep"], default="normal")
    parser.add_argument("--update", action="store_true", help="Incremental update")
    parser.add_argument("--directed", action="store_true", help="Build directed graph")
    parser.add_argument("--no-viz", action="store_true", help="Skip visualization")
    parser.add_argument("--obsidian", action="store_true", help="Generate Obsidian vault")
    parser.add_argument("--obsidian-dir", help="Obsidian vault directory")
    parser.add_argument("--neo4j", action="store_true", help="Export to Neo4j")
    parser.add_argument("--svg", action="store_true", help="Export SVG")
    parser.add_argument("--whisper-model", default="base", help="Whisper model for transcription")
    
    # Subcommands
    subparsers = parser.add_subparsers(dest="command")
    query_parser = subparsers.add_parser("query", help="Query the graph")
    query_parser.add_argument("question", help="Question to ask")
    query_parser.add_argument("--dfs", action="store_true", help="Use DFS traversal")
    query_parser.add_argument("--budget", type=int, default=1500, help="Token budget")
    
    path_parser = subparsers.add_parser("path", help="Find shortest path")
    path_parser.add_argument("node_a", help="Start node")
    path_parser.add_argument("node_b", help="End node")
    
    explain_parser = subparsers.add_parser("explain", help="Explain a node")
    explain_parser.add_argument("node", help="Node to explain")
    
    add_parser = subparsers.add_parser("add", help="Add URL to corpus")
    add_parser.add_argument("url", help="URL to add")
    add_parser.add_argument("--author", help="Author name")
    add_parser.add_argument("--contributor", help="Contributor name")
    
    args = parser.parse_args()
    
    OUT_DIR.mkdir(exist_ok=True)
    python = get_python()
    ensure_installed(python)
    
    # Handle subcommands
    if args.command == "query":
        query_graph(python, args.question, args.dfs, args.budget)
        return
    elif args.command == "path":
        path_between(python, args.node_a, args.node_b)
        return
    elif args.command == "explain":
        explain_node(python, args.node)
        return
    elif args.command == "add":
        # TODO: implement add
        print("Add command - AI handles URL ingestion")
        return
    
    input_path = Path(args.input).resolve()
    
    # Step 1: Detect
    print("Step 1: Detecting files...")
    detect_data = detect(python, input_path)
    print_summary(detect_data)
    
    if detect_data.get("total_files", 0) == 0:
        print("No supported files found.")
        sys.exit(1)
    
    # Check for large corpus
    if detect_data.get("total_words", 0) > 2_000_000 or detect_data.get("total_files", 0) > 200:
        print("\n⚠️  Large corpus detected. AI should ask user which subfolder to run on.")
        print(json.dumps({"needs_user_decision": True, "reason": "large_corpus"}))
        sys.exit(2)  # Special exit code for AI to handle
    
    # Step 2: AST extraction (code files)
    print("\nStep 2: AST extraction...")
    ast_stats = extract_ast(python)
    print(f"AST: {ast_stats['nodes']} nodes, {ast_stats['edges']} edges")
    
    # Step 3: Semantic extraction (needs AI to dispatch subagents)
    print("\nStep 3: Checking semantic cache...")
    cached, uncached = check_semantic_cache(python)
    print(f"Cache: {cached} files hit, {uncached} files need extraction")
    
    if uncached > 0:
        # Signal to AI that subagent dispatch is needed
        print(json.dumps({
            "needs_semantic_extraction": True,
            "uncached_files": uncached,
            "uncached_list": str(OUT_DIR / ".graphify_uncached.txt"),
            "deep_mode": args.mode == "deep"
        }))
        print("\n⚠️  AI should dispatch subagents for semantic extraction.")
        print("After extraction, run: ./run.py --continue-from-semantic")
        sys.exit(3)  # Special exit code
    
    # If all cached, merge and continue
    merge_cached_and_new(python)
    merge_ast_and_semantic(python)
    
    # Step 4: Build and cluster
    print("\nStep 4: Building graph and clustering...")
    build_and_cluster(python, str(input_path), args.directed)
    
    # Step 5: AI labels communities (signal this)
    print("\n⚠️  AI should now label communities based on .graphify_analysis.json")
    print("After labeling, AI calls update_report_with_labels()")
    
    # Step 6: Export
    if not args.no_viz:
        print("\nStep 6: Generating HTML...")
        export_html(python)
    
    if args.obsidian:
        export_obsidian(python, args.obsidian_dir)
    
    # Cleanup
    cleanup()
    
    print(f"\n✅ Graph complete. Outputs in {OUT_DIR.resolve()}/")
    print("  graph.html      - interactive graph")
    print("  GRAPH_REPORT.md - audit report")
    print("  graph.json      - raw graph data")

if __name__ == "__main__":
    main()
