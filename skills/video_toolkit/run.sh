#!/bin/bash
# Video Toolkit CLI wrapper
# Usage:
#   ./run.sh setup              # verify/install dependencies
#   ./run.sh create <name>      # create new project from template
#   ./run.sh tts <text> <out>   # generate voiceover
#   ./run.sh image <prompt> <out> # generate image
#   ./run.sh music <preset> <duration> <out> # generate background music
#   ./run.sh render <project>   # render final video

set -e

TOOLKIT="${TOOLKIT:-$HOME/.openclaw/workspace/claude-code-video-toolkit}"

if [ ! -d "$TOOLKIT" ]; then
    echo "ERROR: Toolkit not found at $TOOLKIT"
    echo "Clone it: git clone <repo> $TOOLKIT"
    exit 1
fi

cd "$TOOLKIT"

case "${1:-help}" in
    setup)
        echo "Checking setup..."
        python3 tools/verify_setup.py
        ;;
    
    create)
        PROJECT="${2:?Usage: ./run.sh create <project_name>}"
        TEMPLATE="${3:-product-demo}"
        echo "Creating project: $PROJECT (template: $TEMPLATE)"
        cp -r "templates/$TEMPLATE" "projects/$PROJECT"
        cd "projects/$PROJECT"
        npm install
        echo "Project created at: $TOOLKIT/projects/$PROJECT"
        echo "Edit config: projects/$PROJECT/src/config/demo-config.ts"
        ;;
    
    tts)
        TEXT="${2:?Usage: ./run.sh tts <text> <output.mp3>}"
        OUTPUT="${3:?Usage: ./run.sh tts <text> <output.mp3>}"
        SPEAKER="${SPEAKER:-Ryan}"
        TONE="${TONE:-warm}"
        echo "Generating voiceover..."
        python3 tools/qwen3_tts.py --text "$TEXT" --speaker "$SPEAKER" --tone "$TONE" --output "$OUTPUT" --cloud modal --progress json
        ;;
    
    image)
        PROMPT="${2:?Usage: ./run.sh image <prompt> <output.png>}"
        OUTPUT="${3:?Usage: ./run.sh image <prompt> <output.png>}"
        WIDTH="${WIDTH:-1920}"
        HEIGHT="${HEIGHT:-1080}"
        echo "Generating image..."
        python3 tools/flux2.py --prompt "$PROMPT" --width "$WIDTH" --height "$HEIGHT" --output "$OUTPUT" --cloud modal --progress json
        ;;
    
    music)
        PRESET="${2:?Usage: ./run.sh music <preset> <duration> <output.mp3>}"
        DURATION="${3:?Usage: ./run.sh music <preset> <duration> <output.mp3>}"
        OUTPUT="${4:?Usage: ./run.sh music <preset> <duration> <output.mp3>}"
        echo "Generating music (preset: $PRESET, ${DURATION}s)..."
        python3 tools/music_gen.py --preset "$PRESET" --duration "$DURATION" --output "$OUTPUT" --progress json
        ;;
    
    video)
        PROMPT="${2:?Usage: ./run.sh video <prompt> <output.mp4>}"
        OUTPUT="${3:?Usage: ./run.sh video <prompt> <output.mp4>}"
        echo "Generating video clip..."
        python3 tools/ltx2.py --prompt "$PROMPT" --output "$OUTPUT" --cloud modal --progress json
        ;;
    
    narrator)
        IMAGE="${2:?Usage: ./run.sh narrator <image.png> <audio.mp3> <output.mp4>}"
        AUDIO="${3:?Usage: ./run.sh narrator <image.png> <audio.mp3> <output.mp4>}"
        OUTPUT="${4:?Usage: ./run.sh narrator <image.png> <audio.mp3> <output.mp4>}"
        echo "Generating talking head..."
        python3 tools/sadtalker.py --image "$IMAGE" --audio "$AUDIO" --preprocess full --still --expression-scale 0.8 --output "$OUTPUT" --cloud modal --progress json
        ;;
    
    chain)
        SCENES_DIR="${2:?Usage: ./run.sh chain <scenes_dir> <output_dir> <start> <end>}"
        OUTPUT_DIR="${3:?Usage: ./run.sh chain <scenes_dir> <output_dir> <start> <end>}"
        START="${4:-1}"
        END="${5:-30}"
        PROMPT="${CHAIN_PROMPT:-Cinematic continuation, flowing transition}"
        echo "Chaining scenes $START-$END..."
        python3 tools/chain_video.py --scenes-dir "$SCENES_DIR" --output-dir "$OUTPUT_DIR" --prompt "$PROMPT" --start "$START" --end "$END" --progress json
        ;;
    
    render)
        PROJECT="${2:?Usage: ./run.sh render <project_name>}"
        echo "Rendering project: $PROJECT"
        cd "projects/$PROJECT"
        npm run render
        echo "Output: projects/$PROJECT/out/video.mp4"
        ;;
    
    preview)
        PROJECT="${2:?Usage: ./run.sh preview <project_name> <frame>}"
        FRAME="${3:-100}"
        OUTPUT="${4:-/tmp/preview.png}"
        cd "projects/$PROJECT"
        npx remotion still src/index.ts ProductDemo --frame="$FRAME" --output="$OUTPUT"
        echo "Preview saved: $OUTPUT"
        ;;
    
    help|*)
        echo "Video Toolkit CLI"
        echo ""
        echo "Commands:"
        echo "  setup                              Check/install dependencies"
        echo "  create <name> [template]           Create project (templates: product-demo, sprint-review)"
        echo "  tts <text> <output.mp3>           Generate voiceover (env: SPEAKER, TONE)"
        echo "  image <prompt> <output.png>        Generate image (env: WIDTH, HEIGHT)"
        echo "  music <preset> <duration> <out>    Generate music (presets: corporate-bg, epic, chill)"
        echo "  video <prompt> <output.mp4>        Generate video clip"
        echo "  narrator <img> <audio> <out>       Generate talking head"
        echo "  chain <scenes> <out> <start> <end> Chain scene images into video"
        echo "  render <project>                   Render final video"
        echo "  preview <project> <frame>          Preview a frame"
        echo ""
        echo "Toolkit path: $TOOLKIT"
        ;;
esac
