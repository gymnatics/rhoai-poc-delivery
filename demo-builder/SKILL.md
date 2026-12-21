---
name: demo-builder
description: Build a reusable, public Red Hat OpenShift AI demo end to end from one call - intake questions, PRD, research and tier check, repo from the gymnatics/rhoai-demo-template, offline build, live build step by step with a watcher, 3-cycle reliability gate, scripted recording with the rhoai-demo-kit recorder (prompt-aware terminal, caption strip, fast-forward, explain captions), talk tracks and run sheet, publish, and registration in the RHOAI toolkit (pinned tag + SHA). Orchestrates opus-planner, sonnet-executor and sonnet-scribe with bundled scripts (new-demo, gate, live-steps, reliability, register) and gates G1-G7. Also migrates an in-repo toolkit demo (demo/*) to its own repo, and re-validates or re-records an existing demo for a new RHOAI release. Trigger on "new demo", "build a demo", "create a demo repo", "turn this into a demo", "migrate a demo", "demo PRD", "make the demo portable", "record the demo", "re-record", "publish the demo", "register the demo", "demo storyboard", "/demo-builder", "/new-demo".
---

# Demo builder

One call takes a demo from idea to a tested, recorded, registered repo. This file is the orchestration; the details
live next to it. `$SKILL` = this folder.

| Need | Where |
|---|---|
| Intake questions (Phase 1) | `$SKILL/reference/intake.md` |
| Gate pass criteria + evidence (G1-G7) | `$SKILL/reference/gates.md` (authoritative) |
| Subagent briefs | `$SKILL/prompts/*.md` (fill `{{PLACEHOLDERS}}`, always append `prompts/_constraints.md`) |
| Scripts | `$SKILL/bin/{new-demo,gate,live-steps,reliability,register}.sh` (each prints usage with `-h`) |
| Templates | `$SKILL/templates/{PRD,Decisions}.md`, `run-sheet.html`, `talk-tracks.md` |
| Lessons / readiness | `$SKILL/reference/demo-lessons.md`, `readiness-checklist.md`, PoC `lessons-learned.md` |
| Shared PoC tools | `$SKILL/scripts/` (symlink to poc-delivery): `scan-public.sh`, `refresh-logins.sh`, ... |

Tooling the scripts drive: **template** `github.com/gymnatics/rhoai-demo-template` (contract: `deploy.sh
deploy|verify|cleanup|status|render`, `--only`, `--list-steps`, `lib/optional/{images,maas,relogin,image-build}`,
offline harness, recording skeleton); **kit** `github.com/gymnatics/rhoai-demo-kit` v0.3.0+ (`rdk validate|redact|
render|login|snap|record|runsheet`, recorder `@gymnatics/rhoai-demo-kit/recorder`); **toolkit** RHOAI toolkit
`scripts/deploy-external-demo.sh` + `lib/external-demos.conf` (guide `docs/guides/EXTERNAL-DEMOS.md`).
**Worked example:** `gymnatics/openshell-sandbox-demo` (canonical PRD/Decisions in `~/.claude/plans/demos/openshell-sandbox/`).

Framework decisions (plan `~/.claude/plans/new-demos-framework.md` wins if it disagrees): one public `gymnatics/<name>-demo`
repo per demo; `Architecture.md` committed; `PRD.md`/`Decisions.md` gitignored, canonical in
`$DEMO_BUILDER_STATE/<name>/` (default `~/.local/state/demo-builder/<name>/`; mirror to `~/.claude/plans/demos/<name>/`)
and symlinked into the repo; kustomize + thin `deploy.sh` (ArgoCD-ready, ArgoCD later); videos in
`~/DemoVideos/<name>/<version>/` + Google Drive, never GitHub; captions + highlights, no narration.

## Phases (each ends at its gate; never skip a gate)

| Phase | Who | What | Gate |
|---|---|---|---|
| 1 Intake + PRD | main | Ask `intake.md` in its 3 batches (AskUserQuestion, Recommended first; skip what the request already answers). Write PRD from `templates/PRD.md`, start `Decisions.md` with `(user)` lines. | **G1** |
| 2 Research + architecture | opus-planner `prompts/planner-research.md`; main | Tier table with sources (use the `rhoai-knowledge` skill), how each proof point is produced and observed, on-screen noise list, go/no-go spikes (run cheap ones yourself), read-only cluster facts (`toolkit-ops`). User approves the install list. | **G2** |
| 3 Offline build | main: `bin/new-demo.sh`; opus-planner `planner-build-plan.md`; sonnet-executor `executor-offline-build.md`; sonnet-scribe `scribe-docs.md` | Scaffold from the template, plan, build per plan in the demo clone, docs. Verify in the main thread (re-run `bin/gate.sh`), push, draft PR. | **G3** |
| 4 Live build + reliability | main only | `bin/live-steps.sh` (one `--only` step at a time, watcher), fix failures in the repo (`planner-diagnose.md` with the diagnosis bundle if not obvious), then `bin/reliability.sh --cycles 3`. Fill `COMPATIBILITY.md` from `compat-row.md`. | **G4** |
| 5 Record + present | main: `rdk snap`, `rdk record`; sonnet-executor `executor-recording-specs.md`; sonnet-scribe `scribe-presenter.md` | Snapshot the live UI first, write storyboard + specs (proof steps scripted, agent waits fast-forwarded, explain captions for noise), record, render, review the contact sheet, talk tracks + run sheet. User reviews the video. | **G5** |
| 6 Publish | main | Mark PR ready, CI + GitGuardian green, merge (user OK), `git tag -a vX.Y.Z` = `demo.yaml` version, push tag. Video to `~/DemoVideos/` (rdk render publishes) and Drive with user OK. | **G6** |
| 7 Register | main: `bin/register.sh`; sonnet-scribe `scribe-register.md` | Toolkit worktree + registry row + offline tests + `--dry-run`, then live `deploy-external-demo.sh <name> --verify` and `check-demos.sh --demo <name>`; scribe adds matrix/tracker/guide rows; toolkit PR (user OK to merge). | **G7** |

Routing rules: the main thread keeps judgement, every cluster mutation, repo creation, push, tag, merge and upload, and
re-verifies whatever a subagent reports. Subagents get self-contained briefs (paths, versions, constraints) and never push.
Launch independent agents in parallel. Long live waits (`live-steps`, `reliability`, `rdk record`, rollouts) run in the
background with a failure-aware Monitor that reports every state change (ImagePullBackOff, CrashLoop, restarts).

## Commands

```bash
# Phase 3 - scaffold (plan only without action flags)
bash $SKILL/bin/new-demo.sh <name> --with maas,images --create --push   # gh repo from template, PRD/Decisions links, feat/v0.1.0, draft PR
bash $SKILL/bin/new-demo.sh <name> --local ~/rhoai-demos-src/rhoai-demo-template --dest /tmp/x   # no GitHub (dry runs, validation)
npm ci && bash $SKILL/bin/gate.sh <repo>                                  # G3 gate (needs npm ci first)

# Phase 4 - live (cluster scripts require --context == `oc config current-context`, else exit 2)
bash $SKILL/bin/live-steps.sh <repo> --context <ctx> [--from STEP|--only STEP]   # exit 1 step/verify failed, 3 watcher bad state, 4 stuck
bash $SKILL/bin/reliability.sh <repo> --context <ctx> --cycles 3 --end deployed  # timings.tsv, idempotency.txt, leftovers.txt, compat-row.md

# Phase 5 - record (from the demo repo)
npx rdk login && npx rdk snap https://<ui>/<page> ...     # selectors before specs (masked PNG + aria snapshot)
npx rdk record --env-script scripts/recording-env.sh --reset scripts/reset-demo.sh --reset-each --min 300 --max 480
npx rdk runsheet                                          # table for scribe-presenter

# Phase 7 - register (tag must be pushed first; never merges)
bash $SKILL/bin/register.sh <repo> vX.Y.Z --tag --push-tag --toolkit ~/Openshift-installation --pr
git -C ~/Openshift-installation worktree remove <worktree printed by register.sh>   # afterwards
```

Script facts: logs and diagnosis bundles go to `$DEMO_BUILDER_STATE/<name>/runs/<timestamp>/` with domains, tokens and
secret-named env values masked; nothing remote or mutating happens without `--create`, `--push`, `--tag`, `--push-tag`,
`--toolkit` or `--pr`; no script takes a secret on argv. `new-demo.sh` needs the PRD with `Status: approved`
(`$DEMO_BUILDER_STATE/<name>/PRD.md` or `--prd`). `compat-row.md` still needs the cluster type filled in by hand.
Env: `DEMO_BUILDER_STATE`, `DEMO_BUILDER_OWNER` (default gymnatics), `DEMO_BUILDER_DEST` (default `~/rhoai-demos-src`),
`DEMO_BUILDER_TEMPLATE`, `DEMO_BUILDER_TOOLKIT`. Tests: `bash $SKILL/tests/run-tests.sh`.

## Build rules that the gates check (details in `demo-lessons.md`)

- **Contract:** standalone `deploy.sh` (bash 3.2, never sources toolkit libs, no `npm install` needed), idempotent `--only`
  steps listed by `--list-steps`; **no state in the checkout** (the toolkit deletes its temp clone): generated secrets in
  labelled cluster Secrets, local-only things in `~/.local/state/<name>/`; kustomize, no envsubst; imperative steps listed
  in `Architecture.md`; cleanup removes everything incl. cross-namespace objects (`tests/live/leftovers.txt`).
- **Verify** = one behavioural check per proof point (TSV, exit 1 on FAIL). Prove behaviour, not log lines; check a CLI's
  real state, not its exit code. LLM-driven runs are opt-in WARN-only.
- **Platform:** images from the installed RHOAI CSV `relatedImages` (pinned fallback); agent demos bring their own
  MaaS subscription; short-lived tokens get an automatic re-login; agent images include `python`/`python3` links and
  `ripgrep`; sourced presenter scripts work in zsh.
- **Recording:** discover selectors with `rdk snap`; terminal acts only via the kit `openTerminal`/`run` (never fixed
  waits); captions never cover the typing line (kit caption strip); LLM output varies per take, so proof steps are
  scripted and captions true for every take; fast-forward agent/build waits over 20 s; an `explain` caption for anything a
  viewer could misread (tool errors, retries, warnings); a non-admin persona whose generated password lives in a Secret
  (`rdk login`) - nobody signs in by hand.

## Migrating an in-repo toolkit demo (`demo/<name>/`)

Same phases. The PRD first decides whether the demo is still worth showing on the current RHOAI. After G7 the toolkit's
`demo/<name>/deploy.sh` becomes a thin pointer that execs `scripts/deploy-external-demo.sh <name>` (translating old flags,
e.g. `--delete` -> `--cleanup`), and that PR removes the demo's base rows from toolkit-ops `demo-specs.conf`.

## Maintaining a demo (new RHOAI release)

`live-steps.sh` + `reliability.sh` on the new version, update `demo.yaml` `rhoai.tested`, `COMPATIBILITY.md`, README
matrix; re-record (G5) if the UI changed; tag a new version; `register.sh` bumps the toolkit row. Tier changes update
`demo.yaml`, captions and talk tracks. Add new lessons to `demo-lessons.md`.

## Rules

No customer names, cluster hostnames or credentials in repos, commits, PRs or on screen (GitGuardian also flags
`pwd=`-style strings); scan before every push; never `--no-verify`; ask before repo creation, cluster installs,
visibility changes, uploads and merges unless the user approved them for this demo (record the approval in
`Decisions.md`); report results faithfully, including failures and skipped steps.
