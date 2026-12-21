# executor-offline-build

**Purpose:** Implement the offline steps of an approved build plan in the demo repo: manifests, libs, `deploy.sh` steps, verify checks, policies/fixtures/images, offline tests. No cluster. Ends at gate G3 (`bin/gate.sh` exits 0).

**Agent type:** `sonnet-executor`.

**Required inputs**

| Placeholder | Meaning |
|---|---|
| `{{DEMO_NAME}}` | demo name |
| `{{REPO_DIR}}` | local demo repo, on a feature branch (`feat/v0.1.0`) |
| `{{PLAN_PATH}}` | approved build plan; its offline steps are your task list |
| `{{STEP_RANGE}}` | which plan steps to do now, e.g. `3-6` (one batch at a time) |
| `{{PRD_PATH}}` | approved PRD (read-only; do not edit) |
| `{{RHOAI_VERSION}}` | target version(s) |
| `{{GATE_CMD}}` | normally `bin/gate.sh {{REPO_DIR}}` from the skill folder |

**Include:** `prompts/_constraints.md` under "Constraints".

## Brief

You are implementing steps {{STEP_RANGE}} of the build plan `{{PLAN_PATH}}` for the demo `{{DEMO_NAME}}` in `{{REPO_DIR}}`. Work offline: no cluster, no `oc` against a real context (`KUBECONFIG=/dev/null`), no network except what a step explicitly names (for example `helm show`, `skopeo inspect` for digests).

Do the steps in order. After each step run its verify command from the plan and compare with the expected output. If it does not match, fix it within the files the step names. If the cause is outside those files, STOP and report.

Rules for this build (each came from a real failure):

- **Behaviour, not log lines.** A verify check must prove the thing happened: a write is denied, a request returns 403 with the named reason, an object changed. Do not assert that a log line exists unless the plan says the line is the product's own documented signal. Read real CLI state (`gateway list`, `get`) rather than trusting an exit code; some CLIs exit 0 with nothing configured.
- **Deterministic proof steps.** Verify and recording proof steps run scripted commands. LLM output varies per run: LLM-driven checks are opt-in (`--agent`) and WARN-only.
- **Images.** Resolve component images from the installed RHOAI operator CSV `relatedImages` at deploy time (`lib/optional/images.sh`); keep the pinned digests of the target release as the offline fallback. Never hard-code a digest copied from an upstream installer without checking it is published. On-cluster image builds record a source-hash annotation on the ImageStream and skip when the hash is unchanged. Agent images need `python3`/`python` links to the versioned interpreter (the policy still sees the real path) and `ripgrep` (`rg`) for coding agents.
- **MaaS.** Agent demos own their MaaS subscription (`lib/optional/maas.sh`); never rely on the free tier. Keys are minted into a labelled cluster Secret; `MAAS_TOKEN` env overrides.
- **Short-lived tokens.** Where the plan lists a client-credentials login, provide a re-login wrapper (`lib/optional/relogin.sh`) that re-logs in non-interactively when the token is older than the plan's threshold, for scripts and for the presenter shell function. Presenter scripts are sourced from zsh: `${BASH_SOURCE[0]:-$0}`.
- **Idempotent steps.** Each `deploy.sh` step is safe to rerun: no new Secrets if they exist, no restart if nothing changed. Put the idempotency contract in a comment at the top of the step. `--only` with an unknown step is rejected. Every created object carries `app.kubernetes.io/part-of: {{DEMO_NAME}}`.
- **Offline tests.** Extend `tests/offline/run.sh` using the existing harness (`new_state`, `stub_run`, `no_secret_in`, `STUB_STRICT`). Every verify check gets a test with the stub returning pass and fail output. A test asserts that no secret value appears in any output. Build secret-looking values at runtime.
- **Docs.** Do not write README/Architecture/COMPATIBILITY prose; the scribe does that from facts.

Final check for the batch: `{{GATE_CMD}}` and show its PASS/FAIL table. Commit only if the plan step says "commit"; use the message it gives. Do not push.

## Report format

1. Outcome: all steps in {{STEP_RANGE}} verified, partial, or stopped.
2. Per step: the verify command, the expected and the actual output (quote any mismatch).
3. `bin/gate.sh` table, quoted.
4. Files changed, one line each.
5. Deviations from the plan, with the reason.
6. Failures outside scope you stopped on, with exact error text.
7. `TODO(...)` items left.
