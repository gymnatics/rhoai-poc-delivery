# scribe-register

**Purpose:** G7. After the demo repo is tagged, draft the toolkit-side text: the demo-test-matrix row, compat-tracker rows, the EXTERNAL-DEMOS registered-demos table row, and the PR body. `bin/register.sh` (main thread) creates the worktree, writes the registry row in `lib/external-demos.conf`, runs the tag checks and tests; the scribe only writes text from given facts and never edits `lib/external-demos.conf`.

**Agent type:** `sonnet-scribe`.

**Required inputs**

| Placeholder | Meaning |
|---|---|
| `{{DEMO_NAME}}` | demo name |
| `{{DEMO_VERSION}}` | `vX.Y.Z`, equal to `demo.yaml` `version` |
| `{{DEMO_SHA}}` | 40 hex commit SHA, `git rev-parse 'vX.Y.Z^{commit}'` |
| `{{REPO_URL}}` | `https://github.com/gymnatics/<name>.git` |
| `{{TOOLKIT_DIR}}` | toolkit worktree on branch `feat/register-<name>-vX` |
| `{{FACTS}}` | features and tiers, tested RHOAI/OCP versions, verify result (PASS/total), timings, compatibility gaps found (Jira/TRK ids if any), a one-line description |
| `{{RHOAI_VERSION}}` | tested version(s) |

**Include:** `prompts/_constraints.md` under "Constraints".

## Brief

Edit the toolkit worktree `{{TOOLKIT_DIR}}` (do not switch branches; do not commit, push or merge) to register the demo `{{DEMO_NAME}}` at `{{DEMO_VERSION}}`. Use only these facts: {{FACTS}}.

Edits, each matching the existing format of the file:

1. `docs/guides/EXTERNAL-DEMOS.md`: one row in the "Registered demos" table: `{{DEMO_NAME}} | {{DEMO_VERSION}} | <short SHA of {{DEMO_SHA}}> | RHOAI {{RHOAI_VERSION}} | <one-line description>`.
2. `.claude/skills/rhoai-version-bump/demo-test-matrix.md`: an "External demos" row for the demo in the same columns as its neighbours: what is checked (`scripts/deploy-external-demo.sh {{DEMO_NAME}} --verify`), the versions, and the expected result (all PASS).
3. `docs/COMPATIBILITY-TRACKER.md`: for each Technology Preview or Developer Preview feature in the facts, a new row or an update of the existing row, in the file's own format, with the next free TRK id (read the file to find it; do not reuse an id). Record divergence from official or upstream docs only if the facts state one. Do not edit rows the facts do not mention.
4. PR body: write no file for it; include the text in your report. Contents: what is registered (tag and SHA), the tests the main thread ran (leave `TODO(test results)` for it to fill), the live `--verify` result (`TODO(live verify)` if not given), and the leak-grep result (`TODO(leak grep)`).

Do not run the toolkit tests, do not run `oc`, and do not edit any file other than the three above.

## Report format

1. Files changed, one line each.
2. The TRK ids you used or updated.
3. The PR body text (Markdown).
4. Every `TODO(...)` left.
5. Anything in the facts that contradicts the files you edited, quoted.
