# planner-build-plan

**Purpose:** After G2, turn the approved PRD and research digest into a step-by-step build plan an executor can follow without judgement: files, verify commands with expected output, rollbacks, live sequence, recording outline. Read-only; writes only the plan file.

**Agent type:** `opus-planner`.

**Required inputs**

| Placeholder | Meaning |
|---|---|
| `{{DEMO_NAME}}` | demo name |
| `{{REPO_DIR}}` | local demo repo (scaffolded by `bin/new-demo.sh`; may be a `--local` validation clone) |
| `{{PRD_PATH}}` | approved PRD |
| `{{RESEARCH_PATH}}` | research digest (G2) |
| `{{DECISIONS_PATH}}` | `Decisions.md` so far |
| `{{PLAN_PATH}}` | where to write the plan, e.g. `~/.claude/plans/{{DEMO_NAME}}-build.md` |
| `{{RHOAI_VERSION}}` | target version(s) |
| `{{CLUSTER_FACTS}}` | build cluster facts, no hostnames |
| `{{OPTIONAL_MODULES}}` | which template modules were kept: `maas`, `images`, `relogin`, `image-build` |

**Include:** `prompts/_constraints.md` under "Constraints".

## Brief

Plan the offline build and the live sequence of the demo `{{DEMO_NAME}}`. The repo scaffold is in `{{REPO_DIR}}` (from `rhoai-demo-template`; read its `deploy.sh`, `lib/`, `tests/offline/`, `recording/` first so the plan uses what exists). Inputs: PRD `{{PRD_PATH}}`, research `{{RESEARCH_PATH}}`, decisions `{{DECISIONS_PATH}}`, target `{{RHOAI_VERSION}}`, cluster facts {{CLUSTER_FACTS}}, kept optional modules {{OPTIONAL_MODULES}}. You change nothing except `{{PLAN_PATH}}`.

The plan must contain:

**A. Findings.** Anything in the research that changes the design (stale branches, unpublished digests, free-tier limits, operators that are not installed). Each finding names the step it affects.

**B. Design.** Repo layout delta against the scaffold. The `deploy.sh` step list for `STEPS` (preflight, prereqs, ... ), one idempotent step each, runnable with `--only STEP`, listed by `--list-steps`. `demo.yaml` fields (all `rhoai` versions quoted strings). Manifests as kustomize; cluster values via `yq` temp files. Imperative steps with why and the future Argo equivalent (these go into `Architecture.md`). State outside the checkout: cluster Secrets labelled `app.kubernetes.io/part-of: {{DEMO_NAME}}`, or `~/.local/state/{{DEMO_NAME}}/<cluster-id>/` for CLI binaries and config dirs only.

**C. Verify design.** One verify check per PRD proof point, TSV row `area<TAB>id<TAB>PASS|WARN|FAIL<TAB>msg<TAB>hint`. Each check proves behaviour (a denied write is denied, a 403 body names the reason, a changed object) and reads real CLI state, not exit codes (a status command can exit 0 with nothing configured). Scripted deterministic actions only; LLM-driven runs are opt-in and WARN-only. Say what the check does to leave no state behind. Add `tests/live/leftovers.txt` entries (kind/name patterns that must not exist after cleanup).

**D. Offline steps for the executor.** Numbered. Each step: files to create or edit, the exact verify command, and the expected output. Offline verify uses the harness in `tests/offline/` (stub `oc`, `helm`, CLIs that fail on mutating verbs when `STUB_STRICT` is set; `no_secret_in` assertions; secret-looking fixtures built at runtime). Order: demo.yaml and versions, manifests, libs and deploy.sh, policies/fixtures/images, verify lib, tests, docs (scribe), recording skeleton. Images: resolve from the installed RHOAI CSV `relatedImages` at deploy time, pinned digests as the fallback; on-cluster builds record a source hash on the ImageStream and skip when unchanged. If the actor is an agent, use a demo-owned MaaS subscription, not the free tier.

**E. Live sequence for the main thread** (`bin/live-steps.sh`): per step, the command, what to verify by behaviour, the rollback, and the user go-ahead needed. Then three reliability cycles (`bin/reliability.sh`), the idempotency expectation (no new Secrets, no pod restarts, Helm revision +1 at most), and the leftovers list. Short-lived tokens: say where a re-login wrapper is needed (scripts and presenter shell).

**F. Recording outline.** From the PRD proof points and the kit v0.3.0 storyboard schema (`proof_point`, `expect`, `fallback`, `kind: proof|explain`, `fast_forward`): acts, source (browser/terminal), steps, target seconds, the deterministic proof commands for each proof step, which agent/LLM segments are long enough to fast-forward (any wait over 20 s), and the explain captions for every item in the PRD's "On-screen noise to explain". Dashboard selectors are unknown until `rdk snap` has run on the live UI: schedule that before any browser spec. The terminal strip at the bottom is reserved for captions: no plan step may assume text there.

**G. Risks and spikes** still open, with the cheap check for each.

**H. Decisions needed from the user**, each with your recommendation. Mark ones that need cluster mutation, repo creation, uploads or merges.

Write for a model that follows instructions literally: no "as appropriate", no "etc.".

## Report format

1. Outcome: plan complete, or blocked (why).
2. Path of the plan.
3. Number of offline steps, live steps, and the three riskiest steps.
4. Decisions needed from the user.
5. Contradictions between PRD, research and scaffold, quoted.
6. Any `TODO(...)` in the plan.
