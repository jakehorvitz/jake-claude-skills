---
name: photo-prompts
description: "A library of 10 battle-tested AI image-editing prompts (4K enhance, professional headshot, anime, GTA style, oil painting, product ad, behind-the-scenes, skin-texture fix, lighting/blur fix, selfie-with-a-celebrity). Use whenever Jake wants to transform, enhance, restyle, or fix a photo — e.g. 'make this a LinkedIn headshot', 'anime me', 'GTA style this pic', '4K enhance this photo', 'turn this into an oil painting', 'make this product shot look premium', 'fix the lighting/blur', or 'put me in a selfie with <celebrity>'. Optimized for Nano Banana / Gemini but works in most AI image editors."
trigger: /photo-prompts
---

# photo-prompts — 10 go-to AI image-editing prompts

A curated set of image-transformation prompts. They work best in **Google's Nano Banana** (the image
model in the Gemini app / Google AI Studio) but transfer to most AI image editors.

## How to run them
1. **Via Jake's connected image MCP** — the Higgsfield `generate_image` tool is available; pass the chosen prompt + the reference photo through it. Use `media_upload_widget` first if the photo is a local file (remote MCP tools can't read chat attachments).
2. **Via Gemini / Nano Banana directly** — Gemini → "Create images" / image tool → select Nano Banana → upload the photo → paste the prompt → generate. Re-run or tweak wording for a different look.

Pick the prompt that matches what Jake asked for, fill any `[bracket]`, and run it. The recurring trick
across all of these is **identity preservation** — every prompt explicitly tells the model to keep the
face/subject/composition the same and only change what's asked. Keep that clause; it's why they work.

## The 10 prompts

### 1. 4K Enhance — crisp, high-res, subject unchanged
```
Upscale this image to 4K resolution. Enhance sharpness, lighting, color depth, and fine detail to a clean, editorial, professional standard. Do not change the composition, the subject, or any facial features — keep everything exactly the same, just sharper and higher resolution.
```

### 2. Behind-the-Scenes — normal photo → photoshoot set
```
Transform this image into a behind-the-scenes photo of a professional photoshoot. Show the same subject being photographed on a film set, surrounded by studio lights, softboxes, light stands, and a camera on a tripod, with a small crew in the background. Keep the subject's face, outfit, and pose exactly the same. Cinematic, realistic, documentary style.
```

### 3. Lighting & Blur Fix — sharpen soft/blurry shots, fix uneven light
```
Sharpen this photo and remove all motion blur and softness. Fix the lighting so the subject is evenly and naturally lit, recover lost detail in the shadows and highlights, and balance the color. Keep the subject and composition identical — only improve clarity, focus, and lighting. Photorealistic result.
```

### 4. Painting Effect — fine-art oil painting
```
Recreate this photo as a museum-quality oil painting. Use visible oil paint textures, expressive brushstrokes, classical lighting, and rich color. Preserve the exact likeness, pose, and composition of the original. Finish it like a framed fine-art portrait.
```

### 5. Professional Portrait — casual selfie → LinkedIn headshot
```
Turn this photo into a professional corporate headshot. Keep my exact face, hairstyle, and skin tone. Dress me in clean professional business attire, place me against a soft neutral studio background with flattering soft lighting, sharp focus on the eyes, and a confident, approachable expression. Photorealistic and LinkedIn-ready.
```

### 6. GTA Effect — GTA V loading-screen illustration
```
Transform this photo into the style of a Grand Theft Auto V loading screen. Bold cel-shaded digital illustration, thick clean outlines, saturated colors, dramatic composition, and a stylized urban background. Keep my likeness and pose recognizable. GTA cover-art aesthetic.
```

### 7. Skin Texture Enhancement — kill the plastic AI look
```
Enhance the skin on this portrait to look photorealistic and natural. Add real skin texture — visible pores, fine vellus hair, subtle imperfections, and a natural sheen. Keep the eyes sharp and detailed with natural soft shadows. Avoid any plastic, over-smoothed, or airbrushed look. Keep the face and identity exactly the same.
```

### 8. Product Ad — premium commercial product photo
```
Create a premium commercial advertising photo of this product. Hero shot with soft studio lighting, premium textures, a clean minimal background, cinematic depth of field, and sharp product details. Keep the product exactly as it is — same label, shape, and colors. High-end, magazine-quality commercial aesthetic.
```

### 9. Famous Selfie — realistic selfie next to anyone (fill the bracket)
```
Generate a realistic selfie of the uploaded person standing next to [celebrity name]. Match the lighting, camera angle, and skin tones for both people, align the shadows and perspective naturally, and add subtle depth of field. Casual, natural, phone-camera selfie style.
```
> Replace `[celebrity name]` with whoever — works best with well-known public figures.

### 10. Anime — clean anime illustration
```
Transform this photo into a high-quality anime illustration. Clean anime line art, expressive eyes, cel shading, vibrant colors, and detailed anime-style hair, in the style of a modern Japanese anime. Keep my features, hairstyle, and outfit recognizable.
```

## Tips for better results
- Upload a clear, well-lit reference photo.
- Be specific — describe any change in plain language.
- If the first result isn't right, re-run or add a follow-up (e.g. "keep my face exactly the same").
- For cleanest quality, use the Pro / Thinking model if available.
