#!/bin/bash
cd "$(dirname "$0")"
echo "Study app running at http://localhost:8765  (Ctrl-C to stop)"
python3 -m http.server 8765
