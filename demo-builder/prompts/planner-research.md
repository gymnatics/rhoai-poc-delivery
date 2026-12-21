# planner-research

**Purpose:** Gate G2 input. Find out how each proof point in the approved PRD is produced and observed on the target RHOAI version, which features are GA, TP or DP, what must be installed, and which unknowns need a cheap spike. Read-only. Produces a research digest, not a build plan.

**Agent type:** `opus-planner` (use `general-purpose` instead if the research needs WebFetch/WebSearch and the planner has no web tools).

**Required inputs**

| Placeholder | Meaning |
|---|---|
| `{{DEMO_NAME}}` | demo name, `^[a-z0-9]([a-z0-9-]{0,40}[a-z0-9])?$` |
| `{{PRD_PATH}}` | approved PRD (`Status: approved`) |
| `{{RHOAI_VERSION}}` | target version(s), e.g. `3.6` |
| `{{CLUSTER_FACTS}}` | what is known about the build cluster: OCP version, installed operators, DSC state, model and MaaS facts (no hostnames) |
| `{{RESEARCH_PATH}}` | where to write the digest, e.g. `~/.claude/plans/demos/{{DEMO_NAME}}/research-<date>.md` |
| `{{KUBE_CONTEXT}}` | optional: read-only cluster context name; omit if no cluster access is allowed |

**Include:** `prompts/_constraints.md` under "Constraints".

## Brief

You are researching how to build the demo `{{DEMO_NAME}}`. Nothing is built yet and you change nothing except the one digest file named below.

Read first: the PRD at `{{PRD_PATH}}` (goal, audience, proof points with acceptance criteria, non-goals, honesty constraints, on-screen noise to explain). Cluster facts known so far: {{CLUSTER_FACTS}}.

Answer, with a source for every claim (doc URL with section, upstream file and commit/tag, or `oc` output):

1. **Tier per feature.** For every product feature on screen, the support tier (GA / Technology Preview / Developer Preview / experimental) on `{{RHOAI_VERSION}}`, with the Red Hat doc or release note that says so. Developer Preview features need an explicit OK from the user: flag them. If the toolkit's `rhoai-knowledge` skill or `docs/COMPATIBILITY-TRACKER.md` disagrees with the docs, report both.
2. **How each proof point is produced and observed.** For each PRD proof point: the exact commands or UI steps that produce the behaviour, and the observable evidence (log line, HTTP status, field value, screenshot region). Use the upstream source at the exact version RHOAI ships, not `main`, unless the RHOAI build is only on `main`; in that case pin a commit SHA and say so. Prefer evidence that proves behaviour (a denied write, a 403 body, a changed object) over a log line that a different build may not print.
3. **Images.** Which images the demo needs. Check whether the installed RHOAI operator CSV `relatedImages` carries them (read-only: `oc get csv -A -o json`). Upstream installer configs can pin digests that were never published; test a pinned digest with `skopeo`-style manifest queries or `helm show` where possible. Recommend: resolve from the CSV at deploy time, keep the release's digests as the offline fallback. If the upstream agent image lacks `python3`, `curl` or `rg`, say what is missing.
4. **Model and MaaS.** If the actor is an agent: model name, tool-calling parser flags, context length, and the MaaS subscription limits. A free tier with a low tokens-per-minute limit is unusable for an agent: recommend a demo-owned subscription and say what limit the demo needs.
5. **Authentication.** How a CLI or script authenticates non-interactively. Note token lifetimes. Client-credentials access tokens are short (often 5 minutes) and have no refresh token: say how scripts and the presenter shell re-login.
6. **Prerequisites and installs.** DSC components, operators (channel, install mode, namespace), CRDs, GPUs, IdP, storage. Mark which exist on the build cluster (read-only check) and list what the demo would have to install. Operator channel deprecations versus support matrices often disagree: report both and the OCP version rule.
7. **Imperative steps.** Which parts cannot be declarative (realm imports are create-only, CLI registration, image builds, secret generation). For each: why, and the future ArgoCD equivalent.
8. **Licences and reuse.** Licence of every upstream repo or asset you propose to read, copy or depend on. Do not read or recommend copying repos without a licence.
9. **Spikes.** A table of unknowns, each with a cheap spike (command, expected result, what a failure means, whether it needs cluster mutation or user approval). Put the go/no-go spikes first.
10. **Recording feasibility.** Which screens (terminal, RHOAI dashboard, product UI, console) the PRD uses, whether each can be driven headless with a non-admin demo user, and which UI selectors are unknown and must be discovered with `rdk snap` before any spec is written. List on-screen messages a viewer could misread as failures (missing files, "command not found", denied telemetry, retries) that the real run will probably show; these become explain captions.

Write the digest to `{{RESEARCH_PATH}}`: one section per question above, a "Decisions needed from the user" list with your recommendation for each, and a "Risks" list. Keep it dense: tables and short bullets.

Do not build, install, apply or edit anything else. Cluster access, if any, is read-only against `{{KUBE_CONTEXT}}`.

## Report format

1. Outcome in one line: complete, or partial with what is missing.
2. Path of the digest.
3. The decisions needed from the user, each with your recommendation (max 10 lines).
4. Go/no-go spikes and what each blocks.
5. Contradictions between sources, quoted.
6. Any `TODO(...)` left in the digest.
