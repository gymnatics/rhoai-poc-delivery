---
name: demo-builder
description: Create a reusable, public Red Hat OpenShift AI demo in its own repo, from the PRD to a tested, recorded, published demo that survives RHOAI upgrades. Phases with checkpoints: PRD and story (audience, proof points, acceptance criteria), tier check and architecture, portable build from the gymnatics/rhoai-demo-template repo (top-level deploy.sh with deploy|verify|cleanup|status|render, demo.yaml, kustomize manifests, fictional brand), live build with reliability and reset, scripted recording with the rhoai-demo-kit recorder and talk tracks (5/15/45 min), redaction and publish, toolkit registration (lib/external-demos.conf, pinned tag + SHA) and maintenance (per-version tests, COMPATIBILITY.md). Also used to migrate an in-repo toolkit demo (demo/*) to its own repo. Trigger on "new demo", "build a demo", "create a demo repo", "turn this into a demo", "migrate a demo", "demo PRD", "make the demo portable", "record the demo", "publish the demo", "demo storyboard", "/demo-builder", "/new-demo".
---

# Demo builder

`$SKILL` = this folder. This skill is the **workflow**; the **tooling** lives in three places:

| Piece | Where | What it gives you |
|---|---|---|
| Template repo | `github.com/gymnatics/rhoai-demo-template` (GitHub template) | the demo repo contract: `deploy.sh`, `lib/common.sh`, kustomize layout, `demo.yaml`, Architecture/README/COMPATIBILITY skeletons, offline tests, CI |
| Kit | `github.com/gymnatics/rhoai-demo-kit` (pinned tag, npm git dependency) | `demo.yaml` + storyboard schemas, `rdk validate`, `rdk redact`, `rdk render` (cards, captions, h264 + soft subs), `rdk login`, `rdk term`, Playwright recorder (`@gymnatics/rhoai-demo-kit/recorder`), reusable CI workflow |
| Toolkit runner | RHOAI toolkit `scripts/deploy-external-demo.sh` + `lib/external-demos.conf` | temp-clones the demo at a pinned tag + SHA, validates, gates on RHOAI version and prereqs, runs the entrypoint, records a registration ConfigMap; guide `docs/guides/EXTERNAL-DEMOS.md` |

Shared PoC tools in `$SKILL/scripts/` (symlink to poc-delivery): `scan-public.sh`, `refresh-logins.sh`,
`deploy-helpers.sh`, `make-presenter-kit.sh`. Templates: `$SKILL/templates/PRD.md`, `run-sheet.html`,
`talk-tracks.md`. Lessons: `$SKILL/reference/demo-lessons.md` (+ PoC `lessons-learned.md`). Gate:
`$SKILL/reference/readiness-checklist.md`.

**Worked examples:** `gymnatics/openshell-sandbox-demo` (built on the template + kit, registered in the toolkit);
`gymnatics/rhoai-ai-governance-demo` (older PoC-to-demo conversion: URL detection, `--brand`, per-cluster run sheet).

**Framework decisions (plan `~/.claude/plans/new-demos-framework.md`; if it disagrees with this skill, the plan wins):**
one public `gymnatics/<name>` repo per demo, created from the template; `Architecture.md` committed, `PRD.md` and
`Decisions.md` gitignored (canonical copies in `~/.claude/plans/demos/<name>/`, symlinked into the repo); kustomize +
thin `deploy.sh` (ArgoCD-ready, ArgoCD itself later); videos in `~/DemoVideos/<name>/<version>/` and Google Drive,
never GitHub; captions + highlight boxes, no narration in v1.

**How a demo differs from a PoC:** it starts from a story, not a requirements sheet; it runs on any cluster with one
command, resets in minutes, keeps working across RHOAI releases, is public with a fictional brand, and its output is a
tested repo and a recording, not a report. Rigour moves from measurement to reliability.

## Phase 1 · PRD and story (nothing else before this)
1. Ask the user: audience (CISO, platform team, data scientists…), the 2–3 things they must leave believing, the "wow"
   moment, length (5 / 15 / 45 min), RHOAI version(s), build cluster, what must not be shown, recording identity.
2. Write `PRD.md` from `$SKILL/templates/PRD.md` (goal, audience, proof points with observable acceptance criteria,
   storyboard outline, non-goals, honesty constraints) and start `Decisions.md` (dated one-liners, who decided).
3. **Checkpoint:** user approves the PRD.

## Phase 2 · Tier check, research, architecture
1. Every feature on screen: tier per target version (GA/TP/DP) via `rhoai-knowledge`, with a source; DP needs an
   explicit OK. Record in `demo.yaml` `features[]`.
2. Research how each proof point is produced and observed (docs + upstream at the exact version RHOAI ships). Save a
   digest next to the PRD. Spike the unknowns cheaply before building (CLI on macOS, kernel features, image access).
3. Prereqs (DSC components, operators, model needs, GPUs, IdP): check the build cluster read-only (`toolkit-ops`).
4. **Checkpoint:** user approves architecture and the list of cluster installs.

## Phase 3 · Build portable (from the template)
`gh repo create gymnatics/<name> --public --template gymnatics/rhoai-demo-template --clone` (after the user confirms),
symlink PRD/Decisions in, branch, then fill the contract:
- **`deploy.sh deploy|verify|cleanup|status|render`**, `-n NS`, `--dry-run` (`DEMO_DRY_RUN=true` = no cluster
  mutation), `--only STEP` (one idempotent step each: preflight, prereqs, …). Standalone, bash 3.2, never sources
  toolkit libs, never needs `npm install`. Inputs the toolkit passes: `DEMO_NAMESPACE`, `RHOAI_VERSION`, `DEMO_REF`,
  `DEMO_SHA`, `DEMO_DRY_RUN`.
- **No state in the checkout.** The toolkit deletes its temp clone after every run, so anything needed later (generated
  passwords, originals to restore on cleanup) goes into cluster Secrets/ConfigMaps labelled with the demo name, or
  `~/.local/state/<name>/<cluster>/` for local-only things (CLI binaries, config dirs).
- **Manifests:** kustomize base + overlays, no envsubst (ArgoCD can't run it). Cluster-specific values: generated with
  yq into a temp file (Helm values) or a kustomize overlay; `-n` via `kustomize edit set namespace` on a temp copy.
  `deploy.sh render` prints exactly what an ArgoCD Application would apply.
- **Imperative steps** (secrets, realm/IdP setup, CLI calls, builds) are allowed, but each one is listed in
  `Architecture.md` → "Imperative steps" (why imperative, future Argo equivalent).
- **verify** = one check per proof point, TSV `area\tid\tPASS|WARN|FAIL\tmsg\thint` to `$TOOLKIT_OPS_RESULTS` or
  stdout, exit 1 on FAIL. Scripted, deterministic actions; prove behaviour, not log lines; LLM-driven runs are opt-in
  and WARN-only.
- **cleanup** idempotent; removes everything it created incl. cross-namespace objects; keeps shared prereqs
  (operators) unless `--with-prereqs`.
- **Images:** prefer the images the installed RHOAI ships (operator CSV `relatedImages`) resolved at deploy time, with
  pinned digests as the offline fallback; your own images built on-cluster from a digest-pinned base; checksums
  verified for every download.
- **Secrets** never on a command line or in output: env or stdin only; generated ones stored in cluster Secrets.
- `--brand` (fictional default) when the story has a company; synthetic data, fixed seed, `.example` / example.com.
- Helper scripts that presenters `source` must work in zsh and bash (`${BASH_SOURCE[0]:-$0}`).
- `toolkit-ops/demo-specs.conf` (+ `notebook-specs.conf`); offline tests with stub `oc`/`helm`/CLIs that fail on
  mutating verbs. Gate: `npx rdk validate`, `npx rdk redact --tracked`, `bash tests/offline/run.sh`, shellcheck.

## Phase 4 · Live build, reliability and reset
- Run `deploy --only <step>` one step at a time on the build cluster, watching each (Monitor: emit every state change,
  incl. ImagePullBackOff/CrashLoop) and verifying before the next. Fix in the repo, never by hand on the cluster.
- Then deploy → verify → demo → reset → demo at least three times; time each step; record flaky steps and fallbacks
  in `Decisions.md` and the run sheet. Re-run `deploy` to prove idempotency (no new secrets, no restarts).
- Reset script for every state-changing step (minutes, not a redeploy). `cleanup`, then a fresh `deploy` from the
  README alone.
- Walk `$SKILL/reference/readiness-checklist.md`.

## Phase 5 · Record and talk tracks
1. Storyboard `recording/storyboard.yaml` (kit schema: acts → steps with `id`, `caption` ≤84 chars/2 lines,
   `min_hold`); one Playwright spec per act in `recording/acts/<act>.spec.ts` using the kit recorder (`test` with the
   `step` fixture, `highlight`, `typeHuman`, `startTerm` for terminal acts via ttyd). Specs skip unless `DEMO_RECORD=1`.
2. Recording identity: a non-admin demo user whose password is generated into a cluster Secret; `rdk login` reads it
   from the env var named by `RDK_LOGIN_PASSWORD_ENV` (never typed, never printed). Nobody signs in by hand.
3. `npm run record`, then `npx rdk render --min <s> --max <s>`, then `npx rdk redact recording/out`; check a contact
   sheet (`ffmpeg -i X.mp4 -vf "fps=1/4,scale=560:-1,tile=6x4" -frames:v 1 sheet.png`); captions must match the product.
4. Run sheet from `$SKILL/templates/run-sheet.html`, talk tracks (5 / 15 / 45 min) from
   `$SKILL/templates/talk-tracks.md`, each step with expected output and fallback.
5. Videos to `~/DemoVideos/<name>/<version>/` (+ `.srt`) and Google Drive (upload only with the user's OK).

## Phase 6 · Publish and register
1. README (what it proves with tiers, prerequisites, quick start, reset, teardown, toolkit usage, support matrix),
   `COMPATIBILITY.md` row filled from the live run, Apache-2.0.
2. `npx rdk redact --tracked` and `bash $SKILL/scripts/scan-public.sh .` clean; PR on the demo repo (CI = kit
   reusable workflow + GitGuardian), merge, then `git tag -a vX.Y.Z` (= `demo.yaml` version) and push the tag.
3. Toolkit PR (never straight to main): row `name|https://github.com/gymnatics/<name>.git|vX.Y.Z|<SHA>|desc` in
   `lib/external-demos.conf` (`SHA=$(git rev-parse 'vX.Y.Z^{commit}')`), run
   `KUBECONFIG=/dev/null bash tests/test-external-demos.sh`, then `scripts/deploy-external-demo.sh <name> --dry-run`
   and a live `--verify`; demo-test-matrix row; compat-tracker rows for TP/DP features (`compat-tracker` skill).

## Migrating an in-repo toolkit demo (`demo/<name>/`)
Same phases, starting with a PRD that decides whether the demo is still worth showing on the current RHOAI. The
toolkit's `demo/<name>/deploy.sh` then becomes a thin pointer that execs `scripts/deploy-external-demo.sh <name>`
(translating old flags, e.g. `--delete` → `--cleanup`), and the migration PR removes the demo's base rows from
toolkit-ops `demo-specs.conf` (the registration ConfigMap specs replace them).

## Phase 7 · Maintain
- Each RHOAI release: `deploy` + `verify` on the new version (rhoai-version-bump test phase runs registered external
  demos), update `demo.yaml` `rhoai.tested`, `COMPATIBILITY.md`, README matrix; re-record when the UI changed; tag a
  new version and bump the toolkit registry row via PR.
- Tier changes (TP → GA, removals) update `demo.yaml`, captions and talk tracks.
- Add lessons to `$SKILL/reference/demo-lessons.md`.

## Rules
Same as poc-delivery: no customer names, cluster hostnames or credentials in repos, commits, PRs or on screen (watch
for strings GitGuardian reads as secrets, e.g. `pwd=`); scan before every push; never `--no-verify`; ask before cluster
installs, repo creation, visibility changes, uploads and merges unless the user has approved them for this demo;
report test results faithfully, including failures.
