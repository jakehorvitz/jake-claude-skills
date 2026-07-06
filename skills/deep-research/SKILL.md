---
name: deep-research
description: "Rigorous multi-source research with verification and citations. Use whenever Jake says 'deep research', '/deepresearch', 'research X (deeply/properly)', 'scout this', 'competitor analysis', 'what's the state of the art on', or any task that needs evidence beyond one quick lookup. Decomposes the question, gathers from multiple independent sources, triangulates, and reports findings with confidence + gaps + citations. Chains web-scraping (site data), instagram-research (social), and context7 (library/API docs)."
trigger: /deepresearch
scripts: ["scripts/search.sh"]
---

# deep-research — evidence, triangulated and cited

Turn a fuzzy question into a sourced answer. The point is not "search once and summarize" — it's to decompose, gather from independent sources, cross-check, and be honest about confidence and gaps.

## Method (run in order)
1. **Frame.** Restate the question in one sentence. Write the 3–6 sub-questions that, answered, settle it. State what a *good* answer must contain (the acceptance bar).
2. **Plan sources.** For each sub-question pick the best source type: web search (`scripts/search.sh` or the agent's native web tool), primary docs (`context7` for libraries/APIs), live site data (`web-scraping`), social (`instagram-research`). Prefer primary/official over blog summaries.
3. **Gather (breadth first).** Pull 3+ independent sources per key claim. Capture the URL + the specific quote/number, not just a vibe. Don't stop at the first plausible result.
4. **Triangulate.** Cross-check claims across sources. Flag disagreements explicitly. Distrust a number that appears in only one place or traces back to a single origin. Watch recency — note publish dates.
5. **Synthesize.** Answer the framed question and each sub-question. Lead with the conclusion, then the evidence. Separate fact (cited) from inference (labelled).
6. **Confidence + gaps.** End with a confidence level (high/medium/low) per major claim and an explicit list of what you could NOT verify and what would close the gap.

## Inputs
- A question/topic, optional scope (timeframe, geography, must-include angles), and depth (quick scan vs exhaustive).

## Outputs
- A findings brief: conclusion → evidence (with inline citations: title + URL) → disagreements → confidence → open gaps. Offer to red-team the conclusion.

## scripts/search.sh
Helper for raw web search. Uses `EXA_API_KEY` then `PERPLEXITY_API_KEY` if set; otherwise it tells you to use the agent's native web search. Usage: `bash scripts/search.sh "your query"`. It returns raw JSON — you still do steps 4–6.

## Edge cases / guardrails
- No API key and no native web tool → say so; don't fabricate sources.
- Never invent citations or numbers. A claim with no source is labelled an inference.
- Paywalled/blocked source → note it as a gap rather than guessing its contents.
- For competitor analysis, always pull each competitor's own primary surface (site/app) plus one third-party take.

## External dependencies
- Optional: `EXA_API_KEY` or `PERPLEXITY_API_KEY`. Chains: `web-scraping`, `instagram-research`, `context7`.
