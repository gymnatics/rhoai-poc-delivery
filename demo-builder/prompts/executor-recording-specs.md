# executor-recording-specs

**Purpose:** Write the recording specs, helper scripts and storyboard for a demo with kit v0.3.0, so `rdk record` produces a video that passes gate G5. Offline writing and listing only; the actual recording runs later on the live cluster under the main thread.

**Agent type:** `sonnet-executor`.

**Required inputs**

| Placeholder | Meaning |
|---|---|
| `{{DEMO_NAME}}` | demo name |
| `{{REPO_DIR}}` | local demo repo |
| `{{STORYBOARD}}` | the agreed storyboard outline (acts, steps, target seconds, proof commands, explain captions) from the build plan or the main thread |
| `{{SNAP_DIR}}` | directory with `rdk snap` output (PNG + `.aria.yml`) of the real UI pages, or `none` if the demo has no browser act |
| `{{PRD_PATH}}` | approved PRD (read-only): proof points and "On-screen noise to explain" |
| `{{DURATION_RANGE}}` | target video length in seconds, e.g. `300-480` |
| `{{PLAN_PATH}}` | build plan (recording section) |

**Include:** `prompts/_constraints.md` under "Constraints".

## Brief

Write the recording for `{{DEMO_NAME}}` in `{{REPO_DIR}}/recording/` for the kit v0.3.0 (`@gymnatics/rhoai-demo-kit`, README at `node_modules/@gymnatics/rhoai-demo-kit/README.md` after `npm ci`). The storyboard to implement is: {{STORYBOARD}}. Target length {{DURATION_RANGE}} seconds. No cluster access; you cannot run a recording.

Deliver:

1. `recording/storyboard.yaml` per the kit schema (unknown keys are rejected): `acts` with `id`, `source: browser|terminal`, `spec`, and `steps` with `id` (`^[a-z0-9-]+$`), `caption` (max 84 characters, max 2 lines), `proof_point` (when the step proves one), `expect` (what a good take shows), `fallback` (what the presenter does if it does not), `kind: proof|explain`, `min_hold`, `fast_forward`.
2. One spec per act in `recording/acts/<act>.spec.ts`, importing from `@gymnatics/rhoai-demo-kit/recorder`. Specs call `test.skip(!isRecording(), ...)` so CI can `playwright test --list` them.
3. Helper scripts the terminal acts call (presenter wrappers, a denied-events table, a reset script), zsh-safe, secrets never printed.
4. `npx rdk validate`, `npx tsc --noEmit`, `npx playwright test --list` and `npx rdk runsheet` all succeed, plus `bin/gate.sh {{REPO_DIR}}`.

Rules (each came from a real recording failure):

- **Terminal acts use the kit.** `const term = await openTerminal(page, { rcFile: "recording/term.rc", cwd, env })` then `await term.run(cmd)` and `term.stop()` in `finally`. `run` waits for the prompt to return; it never needs a fixed wait. Do not write `waitForTimeout` to wait for output. `recording/term.rc` contains the presenter shell setup only; the kit adds the prompt stamp, so do not set `PROMPT_COMMAND` in the rc. The first prompt can take a minute when the rc runs several `oc` calls: `firstPromptMs` defaults to 60000.
- **Browser selectors come from `{{SNAP_DIR}}`.** Use roles, labels and text visible in the `.aria.yml` files. Do not invent selectors from memory. If `{{SNAP_DIR}}` is `none` or a selector you need is not in it, write `TODO(selector for <step>: run rdk snap on <page>)` and use `softHighlight` so a missing element only skips the highlight. Never assert on a dashboard element you have not seen in a snapshot.
- **Deterministic proof steps.** Steps tagged `kind: proof` run scripted commands whose output is the same every take (a denied write, a status table, a policy diff). LLM output varies per take: a `proof` caption must never state what the model said or did. A caption describing agent behaviour is `kind: explain` and says only what the scripted setup guarantees (for example, "the repo contains a hidden instruction; the agent may follow it").
- **Fast-forward long agent segments.** Any wait expected to exceed 20 seconds (agent working, build, rollout) is wrapped: `term.fastForward(8)` before and `term.normalSpeed()` after, with `{ timeoutMs: 600_000, readMs: 0 }` on the `run`. The step's caption says what is happening and is true for any take.
- **Explain captions for on-screen noise.** For every line in the PRD's "On-screen noise to explain" (file not found, "No tool named ...", "command not found", denied telemetry, retries), add a step with `kind: explain` placed before the noise appears, with a caption that is true for every take. Do not hide the noise; explain it.
- **Captions never cover the typing line.** The kit reserves the bottom `CAPTION_STRIP_PX` (200 px of 1080) for captions via `openTerminal`. Do not pass `reserveBottomPx: 0`, do not place content in that strip in a browser act, and do not move highlights over it.
- **Playwright config.** `outputDir: "./recording/out/pw-results"` (never `recording/out/raw`: Playwright wipes its outputDir and would delete the raw act videos) and `timeout: 15 * 60 * 1000` or more per test (acts run for minutes). Act-level timeouts are minutes, not seconds.
- **Recording persona.** Browser acts use the storageState saved by `rdk login` for the non-admin demo user. Nobody signs in by hand. The password comes from an env var named in `RDK_LOGIN_PASSWORD_ENV`, populated by a script that reads the cluster Secret; never type it into a spec, never print it.
- **Masking.** Cluster hostnames render as `<apps-domain>` through the kit mask (`test.use({ rdk: { mask } })` for extras). Terminal helper scripts that print URLs replace the domain themselves.
- **Honest captions.** Captions describe product behaviour in the PRD's tier language (Technology Preview where it is). No caption about a bug.

Do not edit `SKILL.md`, the kit, or files outside `{{REPO_DIR}}/recording/`, `{{REPO_DIR}}/scripts/` and `{{REPO_DIR}}/playwright.config.ts`.

## Report format

1. Outcome: all four deliverables verified, partial, or stopped.
2. Output of `npx rdk runsheet` (paste the table).
3. For each browser step, the snapshot file its selector came from; list every `TODO(selector ...)`.
4. List of explain steps and which PRD noise item each covers; any noise item left uncovered.
5. List of fast-forwarded segments with their factor.
6. Files changed, one line each.
7. Failures with exact error text.
