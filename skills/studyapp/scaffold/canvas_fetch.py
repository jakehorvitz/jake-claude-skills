#!/usr/bin/env python3
"""Download a Canvas course's files into _work/canvas. Read-only. Stdlib only."""
import os, sys, json, argparse, urllib.request, urllib.parse, urllib.error, re

ENV_PATH = os.path.expanduser("~/Desktop/Personal Jarvis/.env")

def load_env():
    env = {}
    try:
        with open(ENV_PATH) as f:
            for line in f:
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                env[k.strip()] = v.strip().strip('"').strip("'")
    except FileNotFoundError:
        pass
    return env

def api_get(host, token, path):
    url = path if path.startswith("http") else f"https://{host}{path}"
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {token}"})
    with urllib.request.urlopen(req) as r:
        data = json.loads(r.read().decode())
        link = r.headers.get("Link", "")
    nxt = None
    for part in link.split(","):
        if 'rel="next"' in part:
            m = re.search(r"<([^>]+)>", part)
            if m: nxt = m.group(1)
    return data, nxt

def api_get_all(host, token, path):
    out, nxt = api_get(host, token, path)
    items = list(out)
    while nxt:
        page, nxt = api_get(host, token, nxt)
        items.extend(page)
    return items

def download(url, dest):
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    urllib.request.urlretrieve(url, dest)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--course", default="")
    ap.add_argument("--out", default="./_work/canvas")
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()
    env = load_env()
    token = env.get("CANVAS_API_TOKEN")
    host = env.get("CANVAS_HOST", "ucsb.instructure.com")
    if not token:
        print("No CANVAS_API_TOKEN in .env. One-time setup:")
        print("  Canvas -> Account -> Settings -> '+ New Access Token' -> copy it")
        print(f"  Add to {ENV_PATH}:  CANVAS_API_TOKEN=...   (optional CANVAS_HOST=ucsb.instructure.com)")
        sys.exit(1)
    courses = api_get_all(host, token, "/api/v1/courses?enrollment_state=active&per_page=100")
    named = [c for c in courses if c.get("name")]
    if args.list or not args.course:
        for c in named:
            print(f'{c["id"]}\t{c.get("course_code","")}\t{c["name"]}')
        if not args.course:
            return
    q = args.course.lower()
    matches = [c for c in named if q in c["name"].lower() or q in (c.get("course_code","").lower())]
    if not matches:
        print(f"No course matched '{args.course}'. Use --list to see options."); sys.exit(1)
    course = matches[0]
    print(f'Using course: {course["name"]} (id {course["id"]})')
    cid = course["id"]
    files = api_get_all(host, token, f"/api/v1/courses/{cid}/files?per_page=100")
    n = 0
    for f in files:
        name = f.get("display_name") or f.get("filename") or f"file_{f['id']}"
        url = f.get("url")
        if not url: continue
        download(url, os.path.join(args.out, name)); n += 1
        print(f"  downloaded {name}")
    print(f"Downloaded {n} files to {args.out}")

if __name__ == "__main__":
    main()
