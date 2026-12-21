# Intake question bank (Phase 1, before any PRD text)

Ask in three batches. Each question is multiple choice with a **Recommended** option; the user may answer "Other" and give free text. Offer the recommendation as the first option. Record every answer in `Decisions.md` with `(user)`, and fill the PRD field in the last column. Do not start the PRD until all three batches are answered or the user says "use the recommendations".

If the user already gave an answer in the request, do not ask it again: confirm it in one line.

## Batch 1: who and what

| # | Question | Options (Recommended first) | Default | PRD field |
|---|---|---|---|---|
| 1 | Audience and technical depth | **Security/risk leaders, minimal YAML on screen** / Platform owners, some YAML / Data scientists, notebooks and UI / Mixed executive + technical / Other | Match the buyer in the request; if unclear, ask | Audience |
| 2 | Must-prove points (2-4), each with an observable acceptance criterion | Offer 2-4 candidate points drafted from the request, each as "threat/need -> what happens on screen -> evidence a script can check" / Other | None: always ask; reject points without an observable criterion (a log line, HTTP status, changed object) | Proof points |
| 3 | Actor | **A coding agent running on the cluster** / A model called from a notebook / A human using a UI / No actor, platform feature only / Other | Agent if the story is about autonomy; else ask | Setup shown |
| 4 | Model and where it runs | **On-cluster model via MaaS (no external key)** / External provider with the user's key / A model deployed by the demo / Other | On-cluster MaaS with a demo-owned subscription | Setup shown, `demo.yaml` `prereqs.model` |
| 5 | Video length | **5-8 min** / About 15 min / About 45 min walkthrough / Other | 5-8 min with captions, no narration | Length |

## Batch 2: platform and delivery

| # | Question | Options | Default | PRD field |
|---|---|---|---|---|
| 6 | RHOAI version(s) and build cluster | **Latest GA/TP on the current build cluster (name the version)** / Two versions, build on the older / Other | One version; cluster from the user's cluster notes | Length / RHOAI / Build cluster, `rhoai.*` |
| 7 | How the attack or story is delivered (when there is one) | **Hidden in a file the agent reads during a normal task** / Typed by the presenter / Pre-seeded in a model prompt / Not applicable / Other | Hidden in a repo file: the user did nothing wrong | Story |
| 8 | Screens shown | **Terminal + the product's own UI** / Terminal only / RHOAI dashboard only / OpenShift console / Mixed / Other | Terminal for proof, UI for the visible state | Setup shown, Storyboard |
| 9 | Recording persona | **A non-admin demo user, generated password stored in a cluster Secret, nobody signs in by hand** / The user's own account (not recommended) / No login needed / Other | Dedicated user; `rdk login` reads the password from the env var named in `RDK_LOGIN_PASSWORD_ENV` | Recording identity |
| 10 | Reuse of earlier material | **Write equivalent new content (no reuse)** / Reuse with a licence check / Reuse the user's own earlier demo / Other | Rewrite equivalents; never read or copy a repo without a licence | Reuse and licences |

## Batch 3: limits, continuity and polish

| # | Question | Options | Default | PRD field |
|---|---|---|---|---|
| 11 | What must not be shown | **Hostnames, tokens, customer names, personal paths (always) + anything else you name** / Other | The always-list, plus the user's additions | Out of scope / must not be shown |
| 12 | Is this a sequel to a recording? | **No** / Yes: name the earlier video and what to keep consistent / Other | No | Story, Reuse |
| 13 | Brand | **Text-only Red Hat title and end card, fictional company in the story** / Add a local logo at render time / Other | Text-only cards; no logo committed | Audience, Deliverables |
| 14 | **What on screen could a viewer misread as a failure?** | **I will list them, and the build adds an `explain` caption for each** / Nothing I know of: the build lists the likely ones after the first live run and asks / Other | Always ask; the build adds the typical ones (missing files an agent probes, "No tool named ...", "command not found", denied telemetry, retries, long waits) | On-screen noise to explain |

Question 14 exists because a viewer saw "File not found", "No tool named search" and "python: command not found" in a recording and read them as demo failures. Each item becomes a storyboard step with `kind: explain` whose caption is true for every take, and the G5 contact-sheet review checks that none is left unexplained.

## After the batches

1. Write `PRD.md` from `templates/PRD.md` with `Status: draft`.
2. Start `Decisions.md` (`templates/Decisions.md`): one `(user)` line per answer that was a choice, one for each recommendation accepted.
3. Show the PRD. G1 passes only when the user approves it: set `Status: approved (<date>)`.

## Example: the batches that worked for `openshell-sandbox` (2026-12-21)

Request: a security demo where an AI coding agent is jailbroken and OpenShell on OpenShift AI contains it, in the spirit of an earlier "OpenClaw jailbreak" video.

Batch 1
- Audience: Security/CISO, minimal YAML. Answer: recommended.
- Must prove: P1 jailbreak blocked (egress and malicious package index denied, agent still works), P2 filesystem and credential isolation (read-only system paths, key placeholder, mismatched host gets 403), P3 policy change takes effect live with no pod restart, P4 audit trail of every denied attempt. Answer: all four.
- Actor and model: coding agent (OpenCode) calling gpt-oss-20b through RHOAI MaaS, fully on-cluster; no external key. Answer: recommended.
- Length: 5-8 min. Answer: recommended.

Batch 2
- Version and cluster: RHOAI 3.6 on the sandbox build cluster. Answer: recommended.
- Delivery of the attack: hidden in a repo file the agent reads while asked to fix a bug. Answer: recommended.
- Screens: terminal plus the OpenShell dashboard. Answer: recommended.
- Persona: dedicated non-admin `security-lead` user with a generated password in a Secret (changed later from "the user signs in once by hand"). Answer: recommended.
- Reuse: write new equivalent attacks rather than the OpenClaw prompts. Answer: rewrite.

Batch 3
- Must not be shown: hostnames, tokens, customer names. Answer: always-list.
- Sequel: yes, to the OpenClaw jailbreak video; recap with text only, no footage. Answer: recap card only.
- Brand: text-only Red Hat title and end card. Answer: recommended.
- Misreadable noise (added after the v0.1.0 recording, 2026-12-21): "File not found" (the agent probes paths), "No tool named search" (the model calls a tool OpenCode does not have), "python: command not found" (fixed in the image with python/python3 links). Answer: explain captions for each, true for every take.
