---
name: auto-apply
description: "Automated job application engine — tailor resumes + cover letters per job, render PDFs, email candidates daily matches. Triggers: 'set up auto-apply for X', 'job engine', 'JobLaunch', 'find jobs for'."
trigger: /auto-apply
scripts: ["run.sh"]
---
# auto-apply — tailored job applications per person

Wraps ~/projects/job-apply-agent (JobLaunch). Tailors resume + cover letter per job, loops to score target, renders PDFs, emails candidate daily. Script handles execution; AI handles onboarding and job curation.

## Usage
```bash
./run.sh run [slug]       # Run round (all people if no slug)
./run.sh dry <slug>       # Dry run - emails Jake, no ledger
./run.sh nodiscovery <slug> # Skip Indeed auto-discovery
./run.sh onboard <slug>   # Create new person scaffold
./run.sh status           # Show all people and counts
./run.sh queue <slug>     # Show queued jobs
```

## Inputs
- Person slug / identifier
- Resume source material
- Voice samples (2-4 real cover letters)
- Constraints (what NOT to invent)

## Outputs
- Tailored resume + cover letter PDFs
- Email to candidate with matches
- Updated ledger (sent_jobs.json)

## AI Handles These

### 1. Onboarding interview
Gather from the person:
- Name, email, location (zip), search radius
- Job queries (Indeed search strings)
- Remote OK? Part-time constraints?
- Resume facts, voice samples, hard constraints

### 2. Job curation
When feeding the queue manually:
- Vet each posting for fit + eligibility
- Drop roles they can't get (age gates, required certs, grad requirements)
- Save vetted jobs to `people/<slug>/queue/<name>.md`

### 3. Quality review
Check generated materials for:
- No fabricated experience (constraints.md is law)
- No AI tells (em-dashes, "passionate about", "thrive in")
- Voice matches their samples
- [VERIFY] flags on uncertain claims

## Edge Cases
- **JobLaunch not found** → Clone to ~/projects/job-apply-agent
- **Indeed blocks bot** → Use manual curation via MCP browser
- **Score target not met** → Loop continues, may need constraints relaxed
- **Daily automation** → launchd plist at ~/Library/LaunchAgents/

## Guardrails
- Engine *prepares and sends* to candidate — they submit themselves
- Never fabricate experience — constraints.md is law
- Ledger (sent_jobs.json) ensures no duplicate applications
