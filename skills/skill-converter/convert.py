#!/usr/bin/env python3
"""
Analyze SKILL.md files to assist with conversion to script-based format.
Outputs structured JSON that AI uses to decide how to convert.

Usage:
    python convert.py analyze <path>        # analyze a single skill
    python convert.py analyze --all         # analyze all skills
    python convert.py write <path> --thin-md <file> --script <file>  # write converted files
"""
import sys
import re
import json
import yaml
from pathlib import Path
from typing import Optional

SKILLS_DIR = Path.home() / ".claude" / "skills"

def parse_frontmatter(content: str) -> tuple[dict, str]:
    """Extract YAML frontmatter and body from markdown."""
    if content.startswith("---"):
        parts = content.split("---", 2)
        if len(parts) >= 3:
            try:
                fm = yaml.safe_load(parts[1]) or {}
                return fm, parts[2].strip()
            except yaml.YAMLError:
                pass
    return {}, content

def extract_code_blocks(content: str) -> list[dict]:
    """Extract all fenced code blocks with their language."""
    pattern = r'```(\w*)\n(.*?)```'
    blocks = []
    for match in re.finditer(pattern, content, re.DOTALL):
        lang = match.group(1) or "text"
        code = match.group(2).strip()
        blocks.append({"lang": lang, "code": code, "start": match.start()})
    return blocks

def extract_sections(content: str) -> dict[str, str]:
    """Extract markdown sections by header."""
    sections = {}
    current_header = "intro"
    current_content = []
    
    for line in content.split("\n"):
        if line.startswith("## "):
            if current_content:
                sections[current_header] = "\n".join(current_content).strip()
            current_header = line[3:].strip().lower()
            current_content = []
        elif line.startswith("# "):
            # Skip h1
            pass
        else:
            current_content.append(line)
    
    if current_content:
        sections[current_header] = "\n".join(current_content).strip()
    
    return sections

def analyze_skill(path: Path) -> dict:
    """Analyze a SKILL.md and return structured info."""
    content = path.read_text()
    frontmatter, body = parse_frontmatter(content)
    code_blocks = extract_code_blocks(body)
    sections = extract_sections(body)
    
    # Count procedural vs reasoning content
    bash_blocks = [b for b in code_blocks if b["lang"] in ("bash", "sh", "shell", "")]
    python_blocks = [b for b in code_blocks if b["lang"] in ("python", "py")]
    total_code_lines = sum(len(b["code"].split("\n")) for b in code_blocks)
    total_lines = len(body.split("\n"))
    
    # Check if already converted
    already_converted = "scripts" in frontmatter
    
    # Detect skill type
    skill_type = "reasoning-only"
    if bash_blocks or python_blocks:
        if len(bash_blocks) > len(python_blocks):
            skill_type = "bash-heavy"
        elif len(python_blocks) > 0:
            skill_type = "python-heavy"
        else:
            skill_type = "mixed"
    
    # Detect external dependencies
    deps = []
    if "mcp" in body.lower():
        deps.append("mcp")
    skill_refs = re.findall(r'`(\w+)` skill|invoke `(\w+)`|chains? (\w+)', body.lower())
    deps.extend([m for group in skill_refs for m in group if m])
    
    return {
        "path": str(path),
        "name": frontmatter.get("name", path.parent.name),
        "description": frontmatter.get("description", ""),
        "trigger": frontmatter.get("trigger", ""),
        "already_converted": already_converted,
        "skill_type": skill_type,
        "stats": {
            "total_lines": total_lines,
            "code_lines": total_code_lines,
            "code_ratio": round(total_code_lines / max(total_lines, 1), 2),
            "bash_blocks": len(bash_blocks),
            "python_blocks": len(python_blocks),
        },
        "sections": list(sections.keys()),
        "external_deps": list(set(deps)),
        "code_blocks": code_blocks,
    }

def analyze_all() -> list[dict]:
    """Analyze all skills in the skills directory."""
    results = []
    for skill_dir in SKILLS_DIR.iterdir():
        if skill_dir.is_dir():
            skill_md = skill_dir / "SKILL.md"
            if skill_md.exists():
                try:
                    results.append(analyze_skill(skill_md))
                except Exception as e:
                    results.append({"path": str(skill_md), "error": str(e)})
    return results

def write_converted(skill_path: Path, thin_md: str, script_content: str, script_name: str):
    """Write converted skill files."""
    skill_dir = skill_path.parent
    
    # Backup original
    backup = skill_dir / "SKILL.md.bak"
    if not backup.exists():
        skill_path.rename(backup)
    else:
        skill_path.unlink()
    
    # Write thin SKILL.md
    (skill_dir / "SKILL.md").write_text(thin_md)
    
    # Write script
    script_path = skill_dir / script_name
    script_path.write_text(script_content)
    script_path.chmod(0o755)
    
    return {"thin_md": str(skill_dir / "SKILL.md"), "script": str(script_path)}

def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    
    cmd = sys.argv[1]
    
    if cmd == "analyze":
        if len(sys.argv) > 2 and sys.argv[2] == "--all":
            results = analyze_all()
            print(json.dumps(results, indent=2))
        elif len(sys.argv) > 2:
            path = Path(sys.argv[2])
            if path.is_dir():
                path = path / "SKILL.md"
            result = analyze_skill(path)
            print(json.dumps(result, indent=2))
        else:
            print("Usage: convert.py analyze <path> | --all")
            sys.exit(1)
    
    elif cmd == "write":
        if len(sys.argv) < 6:
            print("Usage: convert.py write <skill_path> --thin-md <file> --script <file>")
            sys.exit(1)
        # Parse args
        skill_path = Path(sys.argv[2])
        thin_md_file = None
        script_file = None
        i = 3
        while i < len(sys.argv):
            if sys.argv[i] == "--thin-md":
                thin_md_file = Path(sys.argv[i+1])
                i += 2
            elif sys.argv[i] == "--script":
                script_file = Path(sys.argv[i+1])
                i += 2
            else:
                i += 1
        
        if not thin_md_file or not script_file:
            print("Missing --thin-md or --script")
            sys.exit(1)
        
        result = write_converted(
            skill_path if skill_path.name == "SKILL.md" else skill_path / "SKILL.md",
            thin_md_file.read_text(),
            script_file.read_text(),
            script_file.name
        )
        print(json.dumps(result))
    
    else:
        print(f"Unknown command: {cmd}")
        sys.exit(1)

if __name__ == "__main__":
    main()
