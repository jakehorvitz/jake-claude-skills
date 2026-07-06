---
name: video_toolkit
description: "Create professional videos using AI — voiceovers, images, music, talking heads, Remotion rendering. Triggers: 'make a video', 'create an explainer', 'product demo video', 'generate video', 'AI video'."
trigger: /video
scripts: ["run.sh"]
---
# video_toolkit — AI video production

Create professional explainer/product videos using cloud GPU AI (Modal) for generation and Remotion for composition. Script handles tool invocation; AI handles creative decisions.

## Usage
```bash
./run.sh setup                      # verify dependencies
./run.sh create <name>              # create project from template
./run.sh tts "<text>" <out.mp3>     # voiceover (env: SPEAKER, TONE)
./run.sh image "<prompt>" <out.png> # image generation
./run.sh music <preset> <dur> <out> # background music
./run.sh video "<prompt>" <out.mp4> # video clip
./run.sh narrator <img> <audio> <out> # talking head
./run.sh chain <scenes> <out> <start> <end> # chain scenes
./run.sh render <project>           # render final video
```

## Inputs
- Brief/concept for the video
- Product name, tagline, key points
- Desired duration and style

## Outputs
- `projects/<name>/out/video.mp4` — final rendered video
- Generated assets in `projects/<name>/public/`

## AI Handles These

### 1. Script writing
Write scene-by-scene voiceover text. Target ~2 words/second for pacing.
Structure: Title (9s) → Problem (14s) → Solution (13s) → Features → Stats → CTA (10s)

### 2. Prompt engineering
Write FLUX prompts for backgrounds and images. Style: cinematic, professional, brand-appropriate.
Write LTX-2 prompts for B-roll video clips.

### 3. Progress monitoring
Long-running commands use `--progress json`. AI should:
- Monitor stage updates (submit → waiting → processing → complete)
- Report progress to user ("Scene 5/10 complete")
- Handle failures (retry once, then report)

### 4. Config generation
Generate `demo-config.ts` with:
- Scene types: title, problem, solution, demo, feature, stats, cta
- Duration per scene (check voiceover length with ffprobe)
- Content for each scene

### 5. Creative decisions
- Speaker voice (Ryan=neutral, others available)
- Music preset (corporate-bg, epic, chill)
- Color scheme and visual style
- Scene ordering and pacing

## Edge Cases
- **Toolkit missing** → Tell user to clone it to ~/.openclaw/workspace/
- **Modal not configured** → Guide through `modal setup` and endpoint deployment
- **Generation fails** → Retry once, check .env for endpoint URLs
- **Audio too long** → Split into per-scene files, not one long clip

## Cost
Modal: ~$1-3 per 60s video. $30/month free tier.
