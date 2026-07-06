---
name: scroll-hero-site
description: "Build cinematic scroll-driven landing pages with frame-by-frame video scrubbing. Triggers: 'scroll hero', 'cinematic landing page', 'frame scrub', 'luxury product page', 'animated landing'."
trigger: /scroll-hero-site
scripts: ["run.sh"]
---
# scroll-hero-site — cinematic scroll-scrubbed landing page

Builds a single-page site where the hero video scrubs frame-by-frame on scroll (canvas, not `<video>`). Script handles scaffold and frame extraction; AI creates the React components and brand copy.

## Usage
```bash
./run.sh extract <video> <outdir>  # Extract frames (24fps, 1920px)
./run.sh scaffold <name>           # Create Next.js project
./run.sh dev <name>                # Run dev server
```

## Inputs
- Hero video (mp4) — product animation, ideally with explosion/deconstruction
- Product/brand name and details
- Color palette (accent color, brand colors)

## Outputs
- `<project>/public/frames/` — extracted JPEG frames
- `<project>/app/components/` — React components
- Working Next.js 15 + Framer Motion site

## AI Handles These

### 1. Asset generation (Higgsfield MCP)
Generate three assets on pure black background:
1. Base product image (studio-grade, 3/4 angle)
2. Exploded view reference
3. Hero video (orbit → deconstruct animation)

### 2. Component creation
Create these React components (see SKILL.md.bak for full specs):
- **ScrollHero.tsx** — canvas + preloaded frames, rAF scroll loop
- **FeaturesSection.tsx** — 3-col grid with icons, Framer fade-ins
- **SpecsSection.tsx** — 2-col table with real specs
- **ClosingCTA.tsx** — centered CTA with radial glow

### 3. Brand copy
Write real copy (never lorem ipsum):
- Product tagline
- Feature descriptions (6 cards)
- Spec rows (8-10)
- CTA text

## Design Tokens
| Token | Value |
|-------|-------|
| Background | #000000 |
| Text primary | #ffffff |
| Text body | #E5E5E5 |
| Accent | #C8A96E (adapt per brand) |
| Dim text | #888888 (never dimmer) |

Display: Playfair Display 400. Body: Inter 300-500.

## Edge Cases
- **No video provided** → Generate with Higgsfield first
- **Frame extraction fails** → Check ffmpeg installed, video is valid
- **Mobile** → Stack grids to 1 column below 768px

## Non-negotiables
- No `<video>` element — canvas + JPEG frames only
- No scroll event listener — rAF + getBoundingClientRect
- No text dimmer than #888888 on black
- No lorem ipsum
