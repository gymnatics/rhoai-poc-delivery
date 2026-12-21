---
name: poc-delivery
description: Run a customer proof of concept (PoC) on Red Hat OpenShift AI end to end, from the customer's requirements sheet to the formal results report. Phases with checkpoints: intake and scope mapping, support-tier fact-check and plan, build on a (often shared) cluster, measurement with held-out test sets, evidence (fallback videos, executed notebooks, result files), presenter hand-over (step-by-step run sheet, presenter kit, private repo, credentials on the cluster), and the results report with a number-by-number fact-check. Includes reusable tools (Playwright recorder with captions/stopwatch/fast-forward/blank-frame trimming, run-sheet HTML template with timers and a Logins table, refresh-logins, presenter-kit builder, idempotent deploy helpers, public-repo leak scanner, guardrail evaluation harness) and lessons learned. Trigger on "new PoC", "start a PoC", "PoC plan", "requirements sheet", "RFI scenarios", "demo run sheet", "record fallback videos", "presenter kit", "hand over the demo", "PoC report", "fact-check the PoC report", or "/poc-delivery".
---

# PoC delivery

`$SKILL` = this folder. Scripts and templates are referenced as `$SKILL/...`; always call them with absolute paths.
Read `$SKILL/reference/lessons-learned.md` before Phase 3: it is the list of things that went wrong last time.

**Working folder.** Every PoC gets one working folder, named so others see it is the live copy, e.g.
`~/<Customer> POC/<team>-demo-WORKING/`, next to `presenter-kit/` (deliverables only). It becomes the PoC's **private**
git repo in Phase 6. Customer names, cluster URLs and results never go into a public repo (see Rules).

**Companion skills and repos.** `rhoai-knowledge` (support tiers, docs, known issues), `toolkit-ops` (read-only cluster
checks, install), the public demo repo `github.com/gymnatics/rhoai-ai-governance-demo` (ready-made governance scenarios:
MaaS access/quotas/chargeback/budget alerts, NeMo Guardrails PII and injection, MLflow audit, bank assistant, audit
portal; `scripts/setup.sh --brand "<fictional name>"`). Start from that repo when the scenarios overlap.

## Phase 1 · Intake and scope
1. Read the customer's requirements sheet (xlsx: use the `xlsx` skill). For each row record: ID, scenario, what is
   measured, status (Mandatory / Core / Optional), owner team, remarks and comments (scope changes are often only in comments).
2. Build the scope table: rows we own, rows owned by other teams, rows with **no owner** (flag them early; they are
   the report gaps later), and rows that need the customer's data or language.
3. **Checkpoint (ask the user):** environment (dedicated or shared cluster), data (synthetic or customer), language,
   third-party models, deadline, which rows we own. Write the answers into the plan; they are the scope decisions.

## Phase 2 · Fact-check and plan
1. For every capability a row needs, get the support tier on the target RHOAI version (GA / Technology Preview /
   Developer Preview) from `rhoai-knowledge`, with a source. Sub-features can differ from the headline tier.
2. Check the cluster read-only (`toolkit-ops`: infra, platform, MaaS, serving). Note what already exists and who else uses it.
3. Fill `$SKILL/templates/poc-plan.md`: per row the approach, product components, tier, what is measured and how,
   evidence planned, risks. Mark assembled scenarios (GA parts plus our configuration) as such.
4. **Checkpoint:** user approves the plan before any cluster change.

## Phase 3 · Build
- **Shared cluster:** only additive changes; prefix every resource and label it (`app.kubernetes.io/part-of=<slug>`);
  ask before changing anything not created by us (operators, InstallPlans, other teams' namespaces, platform dashboards).
  Never approve pending operator upgrades.
- Manifests live in their own files (`manifests/NN-*.yaml`, `envsubst` with an explicit variable list); no inline YAML.
- Deploy scripts are idempotent: `source $SKILL/scripts/deploy-helpers.sh` and use `build_if_changed` and
  `roll_if_config_changed` (build only when sources change, restart only when image or Secret change).
- Credentials: demo passwords and API keys go into one Secret on the cluster; presenters fetch them with
  `$SKILL/scripts/refresh-logins.sh` (copy into the PoC's `scripts/`, configure `poc.env` and `logins.tsv` from
  `$SKILL/templates/`). Only the cluster admin password is shared by hand.
- Keep a `scripts/verify.sh` health check (N PASS / 0 FAIL) and resets for every live step (e.g. budget windows,
  projects to delete, limits to restore).

## Phase 4 · Measure
- Synthetic data generated with a fixed seed; never customer data unless agreed.
- Detection results: report a **held-out set written separately** and never used for tuning; keep the tuning set as a
  secondary number. Report false positives next to recall, and give confidence bounds for small samples (state the method).
- Every number comes from a result file (CSV/JSONL) or an executed notebook kept in `reports/`. Notebooks get a
  "Reading the output" markdown cell after every result (what each line/column means, what good looks like).
- Guardrail evaluations: `$SKILL/eval/harness.py` (check / transform / chat against NeMo Guardrails, metrics table).
- Log every measured run (date, values) in the plan's progress section: the report is written from that log.

## Phase 5 · Evidence
- Fallback video for every UI step: `$SKILL/scripts/recordings/` (Playwright + Chrome DevTools screencast, 1080p,
  captions, real-time stopwatch, fast-forward badge for waits, blank-white stretches auto-trimmed). Scripts read URLs
  and passwords from the environment, never hard-coded.
- **Check every video** with a contact sheet before accepting it (`ffmpeg -vf "fps=1/4,scale=560:-1,tile=6x4"`):
  wrong state, empty charts, captions that no longer match, unnecessary scrolling.
- Keep only final videos in `recordings/out/`; the recorder removes its working files.

## Phase 6 · Hand-over
1. Run sheet: copy `$SKILL/templates/run-sheet.html` to `RUN-THROUGH.html`. One section per step, written for a
   presenter who has never seen the demo: exact click paths, expected output, talk track with numbers and tiers,
   fallback trigger and video. Refer to notebook cells by content, never by number.
2. Presenter kit and team zip: `$SKILL/scripts/make-presenter-kit.sh` (no secrets, no `.git`).
3. Private repo for the team: `git init`, `.gitignore` (`secrets/`, `node_modules/`, `recordings/out/*/`, caches), a
   README (start here: refresh-logins, verify, run sheet), then `gh repo create --private`, invite collaborators.
   A `DEMO-LOGINS.md` with demo-only logins is acceptable in the private repo; the cluster admin password is not.
4. Generic public version (optional): fictional brand, no customer data; run `$SKILL/scripts/scan-public.sh` before
   every push (blocklist of customer/cluster names kept outside the repo).

## Phase 7 · Report
1. Draft from `$SKILL/templates/report-outline.md`: each RFI question, then the measured answer, then the tier, then
   honest caveats (misses, false positives, overshoot, preview features). Sample apps are labelled sample code.
2. Fact-check every number with `$SKILL/reference/fact-check-checklist.md` against the result files and run log, not
   memory. Recompute statistics. Check dates cover every run. Check coverage claims against the requirements sheet
   (rows owned by other teams, Mandatory rows missing).
3. Edit Google Docs with the Google Workspace MCP: `find_and_replace` for text (it reports success even with zero
   matches: re-read the doc to confirm), `create_bullet_list` for list fixes, table rows inserted then filled from the
   last cell backwards.

## Rules
- Public repos: no customer names, cluster hostnames, credentials, personal emails or real email domains; commits by
  the GitHub noreply address; scan before every push. If something leaks, fix forward immediately, then squash and
  force-push (the user runs the force-push).
- Never print passwords or keys in chat or tool calls; generate files that contain them locally (`umask 077` in a subshell).
- Destructive or outward-facing steps (force-push, repo visibility, invitations, shared-cluster changes) need the user's go-ahead.
- Report results faithfully: a number without a result file behind it is flagged, not repeated.
