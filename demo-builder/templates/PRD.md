# PRD: {{demo name}}   (gitignored: may hold customer or internal context)

Status: draft   <!-- draft | approved (YYYY-MM-DD): G1 needs "approved" and the user's OK -->
Created: {{date}} · Research: {{path to research digest}} · Decisions: ./Decisions.md

**Goal:** one sentence: what the audience should be able to do or believe after the demo.
**Audience:** {{role}}, what they care about, how technical (how much YAML on screen).
**Length:** {{5 / 15 / 45 min}} · **RHOAI:** {{versions}} · **Build cluster:** {{...}}

## Setup shown
- Actor / agent: {{what acts: coding agent, notebook, human in a UI, none}}
- Model: {{name; on-cluster via MaaS (demo-owned subscription) or external key; tool calling needed?}}
- Platform: {{RHOAI version, features with tier, operators}}
- Screens: {{terminal / RHOAI dashboard / product UI / OpenShift console}}

## Proof points (the demo exists to prove these)
Each needs an observable, repeatable acceptance criterion: something a script can check (HTTP status, changed object, denied write), not a log line the build may not print. Behaviour, not wording.
| # | Proof point | Shown by | Acceptance criterion (observable, repeatable) |
|---|---|---|---|
| 1 | {{e.g. jailbreak blocked}} | {{step}} | {{e.g. same commands as before, egress denied, audit event logged}} |

## Story
Opening problem → the 2–3 moments → the "wow" moment → close (what to do next).
- How the story or attack is delivered: {{e.g. hidden in a repo file the agent reads; typed by the presenter}}
- Sequel to: {{earlier recording, or none; what stays consistent}}

## Recording
- Persona: {{user name}} (non-admin). Password generated into a cluster Secret; `rdk login` reads it from the env var named in `RDK_LOGIN_PASSWORD_ENV`; nobody signs in by hand.
- Video: {{length range in seconds for rdk render --min/--max}}; captions + highlight boxes, no narration (v1). Brand: {{text-only cards / local logo at render time}}.
- Terminal vs UI per act: {{outline}}

## On-screen noise to explain
Anything a viewer could misread as a failure. Each item gets a storyboard step with `kind: explain` whose caption is true for every take, and is checked in the G5 contact-sheet review.
| What appears | Why it appears | Explain caption (≤84 chars, true for every take) | Cause fixable instead? |
|---|---|---|---|
| {{e.g. "File not found" lines}} | {{the agent probes paths}} | {{The agent probes the repo; these messages are expected}} | {{no / yes: ...}} |

## Features and tiers
| Feature | Tier per version | Source | OK to show? |
|---|---|---|---|

## Reuse and licences
Reusing earlier material: {{rewrite equivalents / reuse}}. Repos read or copied, with licence: {{list, or none}}. Never read or copy a repo without a licence.

## Out of scope / must not be shown
Always: cluster hostnames, tokens, customer names, personal paths. Also: {{...}}

## Honesty constraints
Support tier statements and upstream-only behaviour that must appear in captions and docs.

## Acceptance for "done"
- `deploy.sh deploy` on a clean cluster, then `deploy.sh verify` all PASS.
- Video passes G5 (contact sheet reviewed, no unexplained errors, captions clear of the typing line, fast-forward on long waits, redaction clean).
- `deploy.sh cleanup` leaves nothing behind.

## Open questions
