#!/bin/bash
# AI Social Media Content CLI - wrapper for inference.sh belt
# Usage:
#   ./run.sh video <prompt>           # TikTok/Reels video (9:16)
#   ./run.sh image <prompt>           # Image generation
#   ./run.sh thumbnail <prompt>       # YouTube thumbnail (16:9)
#   ./run.sh caption <description>    # Generate caption + hashtags
#   ./run.sh tts <text>               # Text to speech
#   ./run.sh avatar <image> <audio>   # Talking head

set -e

# Check belt is installed
if ! command -v belt &> /dev/null; then
    echo "ERROR: belt CLI not found"
    echo "Install: npx skills add belt-sh/cli"
    echo "Then: belt login"
    exit 1
fi

case "${1:-help}" in
    video)
        PROMPT="${2:?Usage: ./run.sh video <prompt>}"
        RATIO="${RATIO:-9:16}"
        echo "Generating video (ratio: $RATIO)..."
        belt app run google/veo-3-1-fast --input "{\"prompt\": \"$PROMPT, vertical format $RATIO, cinematic\"}"
        ;;
    
    image)
        PROMPT="${2:?Usage: ./run.sh image <prompt>}"
        echo "Generating image..."
        belt app run falai/flux-dev --input "{\"prompt\": \"$PROMPT\"}"
        ;;
    
    thumbnail)
        PROMPT="${2:?Usage: ./run.sh thumbnail <prompt>}"
        echo "Generating YouTube thumbnail..."
        belt app run falai/flux-dev --input "{\"prompt\": \"$PROMPT, YouTube thumbnail, attention-grabbing, high contrast, 16:9\"}"
        ;;
    
    caption)
        DESC="${2:?Usage: ./run.sh caption <description>}"
        PLATFORM="${PLATFORM:-Instagram}"
        echo "Generating caption for $PLATFORM..."
        belt app run openrouter/claude-haiku-45 --input "{\"prompt\": \"Write an engaging $PLATFORM caption for: $DESC. Include a hook, value, and call to action. Add 10 relevant hashtags.\"}"
        ;;
    
    hooks)
        TOPIC="${2:?Usage: ./run.sh hooks <topic>}"
        PLATFORM="${PLATFORM:-TikTok}"
        echo "Generating hooks for $PLATFORM..."
        belt app run openrouter/claude-haiku-45 --input "{\"prompt\": \"Generate 5 viral $PLATFORM hooks for a video about: $TOPIC. Use proven patterns: curiosity gap, bold claim, relatable struggle, before/after, tutorial.\"}"
        ;;
    
    tts)
        TEXT="${2:?Usage: ./run.sh tts <text>}"
        VOICE="${VOICE:-af_sarah}"
        echo "Generating voiceover..."
        belt app run infsh/kokoro-tts --input "{\"prompt\": \"$TEXT\", \"voice\": \"$VOICE\"}"
        ;;
    
    avatar)
        IMAGE="${2:?Usage: ./run.sh avatar <image_url> <audio_url>}"
        AUDIO="${3:?Usage: ./run.sh avatar <image_url> <audio_url>}"
        echo "Generating talking head..."
        belt app run bytedance/omnihuman-1-5 --input "{\"image_url\": \"$IMAGE\", \"audio_url\": \"$AUDIO\"}"
        ;;
    
    carousel)
        TOPIC="${2:?Usage: ./run.sh carousel <topic> <count>}"
        COUNT="${3:-5}"
        echo "Generating $COUNT carousel images..."
        for i in $(seq 1 $COUNT); do
            belt app run falai/flux-dev --input "{\"prompt\": \"$TOPIC $i/$COUNT, Instagram aesthetic, consistent style\"}" > "carousel_$i.json"
            echo "Generated carousel_$i.json"
        done
        ;;
    
    repurpose)
        CONCEPT="${2:?Usage: ./run.sh repurpose <concept>}"
        echo "Generating multi-platform content for: $CONCEPT"
        echo "--- TikTok vertical ---"
        belt app run google/veo-3-1-fast --input "{\"prompt\": \"$CONCEPT visualization, vertical 9:16, quick cuts\"}"
        echo "--- Twitter square ---"
        belt app run falai/flux-dev --input "{\"prompt\": \"$CONCEPT infographic, square format, minimal design\"}"
        echo "--- YouTube thumbnail ---"
        belt app run falai/flux-dev --input "{\"prompt\": \"$CONCEPT thumbnail, surprised person, bold text space, 16:9\"}"
        ;;
    
    help|*)
        echo "AI Social Media Content CLI"
        echo ""
        echo "Commands:"
        echo "  video <prompt>              Generate TikTok/Reels video (env: RATIO=9:16)"
        echo "  image <prompt>              Generate image (FLUX)"
        echo "  thumbnail <prompt>          Generate YouTube thumbnail"
        echo "  caption <description>       Generate caption + hashtags (env: PLATFORM)"
        echo "  hooks <topic>               Generate viral hooks (env: PLATFORM)"
        echo "  tts <text>                  Text-to-speech voiceover (env: VOICE)"
        echo "  avatar <img_url> <audio>    Generate talking head"
        echo "  carousel <topic> <count>    Generate carousel images"
        echo "  repurpose <concept>         Generate for multiple platforms"
        echo ""
        echo "Platform formats:"
        echo "  TikTok/Reels: 9:16 vertical, 1080x1920"
        echo "  YouTube: 16:9, 1280x720 (thumbnail)"
        echo "  Twitter/Instagram: 1:1 or 4:5"
        ;;
esac
