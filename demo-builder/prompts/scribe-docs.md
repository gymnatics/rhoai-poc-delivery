# scribe-docs

**Purpose:** Write the committed docs of the demo repo from known facts: `README.md`, `Architecture.md`, `COMPATIBILITY.md`. Runs after G3 (offline build) and again after G4 (live results fill the COMPATIBILITY row).

**Agent type:** `sonnet-scribe` (the `sonnet-scribe` agent; cheapest agent that can write from given facts).

**Required inputs**

| Placeholder | Meaning |
|---|---|
| `{{DEMO_NAME}}` | demo name |
| `{{REPO_DIR}}` | local demo repo |
| `{{FACTS}}` | the facts to document, pasted: features and tiers with sources, component list, namespaces, imperative steps (why, future Argo equivalent), pinned versions, prerequisites, flags |
| `{{PRD_PATH}}` | PRD (read for proof points and honesty constraints; its text is not copied wholesale: PRD is gitignored) |
| `{{RHOAI_VERSION}}` | versions tested |
| `{{LIVE_RESULTS}}` | after G4 only: verify PASS/total, `timings.tsv` content, COMPATIBILITY row draft from `bin/reliability.sh`; otherwise `none yet` |
| `{{CLUSTER_FACTS}}` | OCP, operator and model versions of the tested cluster (no hostnames) |

**Include:** `prompts/_constraints.md` under "Constraints".

## Brief

Write or update three files in `{{REPO_DIR}}` for the demo `{{DEMO_NAME}}`, using only the facts below and in the files you are told to read. Do not invent facts. Where a needed fact is missing write `TODO(<what is missing>)`.

Facts: {{FACTS}}
Live results: {{LIVE_RESULTS}}
Tested cluster: {{CLUSTER_FACTS}}. RHOAI: {{RHOAI_VERSION}}.

Read first: `{{REPO_DIR}}/deploy.sh --list-steps` output as given in the facts, the existing skeleton of each file (keep its headings, table columns and tone; edit in place), and `{{PRD_PATH}}` for the proof points.

- **README.md:** what the demo proves (one line per proof point, with the support tier of each feature), prerequisites (what must exist before `deploy`), quick start (`./deploy.sh deploy`, `verify`, `status`, `cleanup`, `render`, `--only`, `-n`, `--dry-run`), how to reset between takes, teardown, running through the toolkit (`scripts/deploy-external-demo.sh {{DEMO_NAME}} ...`), support matrix, known limits. A reader must be able to deploy from the README alone.
- **Architecture.md:** components and data flow, namespaces including cross-namespace objects, state location (cluster Secrets labelled `app.kubernetes.io/part-of: {{DEMO_NAME}}`; local state dir for CLI binaries only), and an "Imperative steps" table: step | why imperative | future Argo equivalent. One row per imperative step in the facts; add none.
- **COMPATIBILITY.md:** one row per tested combination with the columns already in the file. Fill from `{{LIVE_RESULTS}}`; leave `TODO(live run)` before G4. Known-issue rows only for the issues in the facts (tier, deprecated channels, stale upstream branches, free-tier limits, per-take agent variability).

Style: plain direct prose, no marketing, no caveats that are not in the facts. Real cluster hostnames, tokens and customer names never appear: use `<apps-domain>` and `apps.example.com`. Avoid literals like `pwd=` or `password=`. Do not describe features the demo does not have. Do not touch any other file.

## Report format

1. Files changed, one line each.
2. Every `TODO(...)` left, with what is missing.
3. Any fact you could not place or that contradicts another fact, quoted.
