---
name: demo-builder
description: Create a reusable, public Red Hat OpenShift AI demo in its own repo, from the PRD to a tested, recorded, published demo that survives RHOAI upgrades. Phases with checkpoints: PRD and story (audience, proof points, acceptance criteria), tier check and architecture, portable build to the demo repo contract (top-level deploy.sh, demo.yaml, kustomize manifests, verify/cleanup, fictional brand), reliability and reset, scripted recording and talk tracks (5/15/45 min), redaction and publish, and maintenance (per-version tests, COMPATIBILITY.md, toolkit registration). Shares tools with poc-delivery (recorder, run sheet, deploy helpers, leak scanner). Trigger on "new demo", "build a demo", "create a demo repo", "turn this into a demo", "demo PRD", "make the demo portable", "record the demo", "publish the demo", "demo storyboard", "/demo-builder", "/new-demo".
---

# Demo builder

`$SKILL` = this folder. Shared tools are in `$SKILL/scripts/` (same as the poc-delivery skill) and the run-sheet template
in `$SKILL/templates/run-sheet.html`. Lessons: `$SKILL/reference/lessons-learned.md` (PoC lessons) plus
`$SKILL/reference/demo-lessons.md`. Readiness gate: `$SKILL/reference/readiness-checklist.md`.

**Worked example:** `github.com/gymnatics/rhoai-ai-governance-demo` (a PoC turned into a portable demo: detection of
cluster URLs, `--brand`, `.state/` restore on teardown, idempotent deploys, run sheet rendered per cluster).

**How a demo differs from a PoC:** it starts from a story, not a requirements sheet; it must run on any cluster with
one command, reset in minutes, and keep working across RHOAI releases; it is public with a fictional brand; its output
is a tested repo and a recording, not a report. Rigour moves from measurement to reliability.

**Decisions already made (framework plan `~/.claude/plans/new-demos-framework.md`, if present):** one public
`gymnatics/<name>` repo per demo; top-level standalone `deploy.sh` (the toolkit clones the repo at a pinned tag + SHA
and calls it); `Architecture.md` committed, `PRD.md` and `Decisions.md` gitignored; kustomize manifests and a thin
`deploy.sh` (ArgoCD-ready); videos stored locally (`~/DemoVideos/<demo>/<version>/`) and on Google Drive, never on
GitHub; captions and highlight boxes, no narration in v1. If the plan and this skill disagree, the plan wins.

## Phase 1 · PRD and story (nothing else before this)
1. Ask the user: audience (e.g. CISO, platform team, data scientists), the 2–3 things they must leave believing, the
   "wow" moment, length (5 / 15 / 45 min), RHOAI version(s), cluster to build on, anything that must not be shown.
2. Write `PRD.md` from `$SKILL/templates/PRD.md` (goal, audience, proof points, acceptance criteria per proof point,
   out of scope) and start `Decisions.md` (dated one-liners). Both are gitignored.
3. **Checkpoint:** user approves the PRD.

## Phase 2 · Tier check and architecture
1. For every feature on screen: tier on each target version (GA/TP/DP) via `rhoai-knowledge`, with a source; DP
   features need an explicit OK from the user. Record them in `demo.yaml` `features[]`.
2. Prerequisites: DSC components, operators, model needs (tool calling, context), GPUs, IdP; check the build cluster
   read-only with `toolkit-ops`.
3. Write `Architecture.md` (components, request path, what each proof point exercises) and fill `demo.yaml` from
   `$SKILL/templates/repo/demo.yaml`.
4. **Checkpoint:** user approves architecture and the list of cluster installs (ask again before each install).

## Phase 3 · Build portable
Start from `$SKILL/templates/repo/` (the demo repo contract):
- `deploy.sh` (top level, standalone): detects the cluster from the `oc` login, `--namespace`, `--brand` (fictional
  default), applies kustomize overlays, waits for readiness, records anything cluster-wide it changes in `.state/`.
- `verify/verify.sh`: TSV `PASS|WARN|FAIL check detail`, exit 1 on FAIL; one check per proof point.
- `cleanup/cleanup.sh`: removes everything labelled `app.kubernetes.io/part-of=<name>`, restores `.state/`.
- `manifests/`: kustomize base + overlays; no inline YAML in scripts; secrets created by scripts, never committed.
- Idempotent builds and rollouts (`$SKILL/scripts/deploy-helpers.sh`); credentials kept on the cluster
  (`$SKILL/scripts/refresh-logins.sh` pattern) when presenters need demo logins.
- `toolkit-ops/demo-specs.conf` (+ `notebook-specs.conf`) so `check-demos.sh --demo <name>` can verify it.
- Synthetic data only, fixed seed, reserved domains (example.com) for fake emails.

## Phase 4 · Reliability and reset
- Run deploy → verify → demo → reset → demo at least three times; time each step; anything that fails once goes into
  `Decisions.md` and is fixed or gets a fallback.
- A reset script for every step that changes state (budgets, projects, limits, keys); reset must take minutes.
- Fresh-cluster test: deploy from scratch on a second cluster or namespace, with only the README.
- Walk `$SKILL/reference/readiness-checklist.md`.

## Phase 5 · Record and talk tracks
1. Storyboard first: `$SKILL/templates/storyboard.yaml` (step id, caption, action, proof point, expected screen).
2. Record with `$SKILL/scripts/recordings/` (1080p, captions, real-time stopwatch, fast-forward badge, blank-frame
   trimming; terminal steps as a split screen). Recording identity: a non-admin demo user where possible.
3. Check every video with a contact sheet; captions must still match the product; no hostnames, tokens or customer
   names on screen (redaction gate).
4. Run sheet from `$SKILL/templates/run-sheet.html` and talk tracks from `$SKILL/templates/talk-tracks.md`
   (5 / 15 / 45 min), each step with expected output and a fallback.
5. Videos to `~/DemoVideos/<name>/<version>/` and Google Drive (upload only with the user's OK).

## Phase 6 · Publish
1. README from `$SKILL/templates/repo/README.md` (what it shows with tiers, prerequisites, quick start, reset,
   teardown, layout, support matrix), `COMPATIBILITY.md`, Apache-2.0 `LICENSE`.
2. `bash $SKILL/scripts/scan-public.sh .` must be clean; commits as the GitHub noreply address.
3. Create the repo with `gh repo create gymnatics/<name> --public` only after the user confirms; tag `v0.1.0`.
4. Toolkit side: register the demo (pinned tag + SHA in the external-demos registry once it exists; until then a thin
   `demo/<name>/deploy.sh` wrapper like `demo/ai-governance-demo/deploy.sh`), add it to the rhoai-version-bump
   demo-test-matrix, and compat-tracker rows for TP/DP features (toolkit changes go through a PR, never straight to main).

## Phase 7 · Maintain
- Each RHOAI release: deploy + verify on the new version (rhoai-version-bump test phase), update `demo.yaml`
  `rhoai.tested`, `COMPATIBILITY.md` and the README support matrix; re-record when the UI changed.
- Tier changes (TP → GA, removals) update `demo.yaml`, captions and talk tracks.
- Add new lessons to `$SKILL/reference/demo-lessons.md`.

## Rules
Same as poc-delivery: no customer names, cluster hostnames or credentials in the repo or on screen; scan before every
push; ask before cluster installs, repo creation, visibility changes and uploads; report test results faithfully.
