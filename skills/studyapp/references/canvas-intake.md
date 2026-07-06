# Canvas intake (UCSB LMS)

One of three ways materials enter a study app. This path pulls a course's files
directly from UCSB Canvas via the Canvas REST API using a personal access token.

Script: `scaffold/canvas_fetch.py` (Python 3, stdlib only, **read-only**).

## One-time token setup

1. Log in to Canvas (https://ucsb.instructure.com).
2. Go to **Account -> Settings**.
3. Under "Approved Integrations," click **"+ New Access Token"**.
4. Give it a purpose (e.g. "studyapp"), generate it, and **copy the token** (it is
   shown only once).
5. Add it to `~/Desktop/Personal Jarvis/.env`:

   ```
   CANVAS_API_TOKEN=...your token...
   CANVAS_HOST=ucsb.instructure.com   # optional; this is the default
   ```

A personal access token authenticates directly as you — it works **even with UCSB
SSO / 2FA**. There is no OAuth flow to set up and no browser login to script; the
token is the only credential needed.

## How the skill uses the script (Phase 1)

From the study-app working directory:

1. **List courses** to confirm the right one:

   ```
   python3 scaffold/canvas_fetch.py --list
   ```

   Prints `id  course_code  name` for each active enrollment.

2. **Download a course's files** (match is case-insensitive against name or
   course code; first match wins):

   ```
   python3 scaffold/canvas_fetch.py --course "ARTHST 71" --out _work/canvas
   ```

## Where files land

Downloaded files go to `_work/canvas/` (named by their Canvas display name). From
there they feed the **same extraction pipeline** as folder/upload intake: text is
extracted into `_work/sources_text/`, etc. Canvas is just an alternate source of
the raw files; downstream processing is identical.

## Read-only guarantee

The script performs **only GET requests** (course listing, file metadata, file
downloads). It never POSTs, PUTs, or DELETEs anything on Canvas. It cannot submit
assignments, post to discussions, change settings, or modify any Canvas data. The
token is read from `.env` and used solely as a `Bearer` auth header on those GETs.

## Fallback

If no `CANVAS_API_TOKEN` is present in `.env`, the script prints the one-time setup
instructions above and exits non-zero. In that case the skill falls back to **folder
intake** (point it at a local folder of materials) or **topic-list generation**
(build practice from a syllabus / topic list when no files are available).
