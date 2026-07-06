---
name: ai-social-media-content
description: "Create AI social media content — videos, images, thumbnails, captions, hashtags. Triggers: 'make a TikTok', 'Instagram content', 'YouTube thumbnail', 'social media video', 'reels', 'shorts'."
trigger: /social-ai
scripts: ["run.sh"]
---
# ai-social-media-content — AI-powered social content

Generate platform-native social media content using inference.sh (belt CLI). Script handles generation; AI handles creative direction and prompt engineering.

## Usage
```bash
./run.sh video "<prompt>"           # TikTok/Reels (env: RATIO=9:16)
./run.sh image "<prompt>"           # Image (FLUX)
./run.sh thumbnail "<prompt>"       # YouTube thumbnail
./run.sh caption "<description>"    # Caption + hashtags (env: PLATFORM)
./run.sh hooks "<topic>"            # Viral hooks
./run.sh tts "<text>"               # Voiceover (env: VOICE)
./run.sh avatar <img> <audio>       # Talking head
./run.sh carousel "<topic>" <count> # Carousel images
./run.sh repurpose "<concept>"      # Multi-platform batch
```

## Inputs
- Content brief / concept
- Platform target (TikTok, Instagram, YouTube, Twitter)
- Brand voice and style

## Outputs
- Generated video/image URLs
- Caption text with hashtags
- Hook variations

## AI Handles These

### 1. Prompt engineering
Write detailed prompts for Veo/FLUX that capture:
- Visual style (cinematic, aesthetic, minimal)
- Format requirements (9:16 vertical, 1080x1920)
- Platform conventions (TikTok trends, IG aesthetics)

### 2. Creative strategy
- Hook formulas (curiosity gap, bold claim, before/after)
- Content pillars alignment
- Repurposing long-form → platform-native pieces

### 3. Voice and copy
- Platform-appropriate tone
- Hashtag research (mix of reach + niche)
- CTA phrasing

## Edge Cases
- **Belt not installed** → Guide: `npx skills add belt-sh/cli && belt login`
- **Talking head fails** → Check image URL is accessible, audio is valid format
- **Rate limits** → Space out batch generations

## Platform Formats
| Platform | Aspect | Resolution | Duration |
|----------|--------|------------|----------|
| TikTok/Reels | 9:16 | 1080×1920 | 15-60s |
| YouTube | 16:9 | 1280×720 | thumbnail |
| Twitter | 16:9/1:1 | 1920×1080 | <140s |
