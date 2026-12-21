# Gates G1-G7

A phase is done only when its gate passes. Run the evidence command, read the output, and report PASS or FAIL with the quoted output. A gate that needs the user stops until the user answers. `$SKILL` = the skill folder; `<repo>` = the demo repo.

| Gate | Passes when | Evidence command or artefact |
|---|---|---|
| **G1 PRD** | Every field in `templates/PRD.md` is filled (including proof-point acceptance criteria and "On-screen noise to explain"); `Status: approved (<date>)`; the user said OK | `grep -n '^Status:' PRD.md` shows `approved`; user message in the session; no `{{` left in the file |
| **G2 Architecture** | Tier table with a source per feature; no Developer Preview feature without the user's OK; research digest saved next to the PRD; every go/no-go spike run and recorded; the list of cluster installs approved by the user | `grep -c '{{' PRD.md` is 0; digest path exists; `Decisions.md` has a `(user)` line approving installs |
| **G3 Offline** | `bin/gate.sh <repo>` exits 0 (bash -n, shellcheck -S warning, kustomize build, offline render, `rdk validate`, `rdk redact --tracked`, `scan-public.sh`, tsc, `playwright test --list`, offline tests, no `pwd=`-style literals); draft PR CI green | `bash $SKILL/bin/gate.sh <repo>; echo rc=$?` -> `rc=0`; `gh pr checks <n>` all pass |
| **G4 Live** | `bin/live-steps.sh` ran every step with `--only`, one at a time, all passed; `deploy.sh verify` all PASS; 3 reliability cycles passed; a second `deploy` is idempotent (no new Secrets, no pod restarts, Helm revision +1 at most); zero leftovers after cleanup | `bash $SKILL/bin/live-steps.sh <repo> --context C` rc 0; `bash $SKILL/bin/reliability.sh <repo> --context C --cycles 3` rc 0, `timings.tsv`, leftovers empty |
| **G5 Recording** | See "G5 in detail" below | `rdk record` rc 0; `rdk render` ffprobe asserts; `<name>-<ver>-sheet.png` reviewed; `rdk redact recording/out` rc 0 |
| **G6 Publish** | G3 passes on the release commit; CI green; user OK; tag `vX.Y.Z` equals `demo.yaml` `version` | `npx rdk validate --tag vX.Y.Z`; `gh pr checks`; `git tag -l vX.Y.Z` |
| **G7 Register** | Toolkit draft PR on `feat/register-<name>-vX`: the four toolkit offline tests pass, `deploy-external-demo.sh <name> --dry-run` rc 0, live `--verify` rc 0, leak grep clean, scribe rows written, user OK. Merging is the user's call | `bash $SKILL/bin/register.sh <repo> vX.Y.Z --toolkit DIR --pr`; test tails in the PR body |

## G5 in detail

Before the take:
- Browser selectors were discovered with `rdk snap` on the live UI first; no spec uses a selector that is not in a snapshot.
- Terminal acts use `openTerminal`/`run` (no fixed waits). Proof steps are scripted and deterministic.
- Every item in the PRD's "On-screen noise to explain" has a storyboard step with `kind: explain`, with a caption that is true for every take.
- `playwright.config.ts` has `outputDir: "./recording/out/pw-results"` and a timeout of minutes.

After the take (all must hold):
1. `rdk record` exits 0.
2. Outcome (`proof`) captions are written only for steps run by scripted commands; none states what the model said.
3. Duration is inside the PRD range (`--min`/`--max`).
4. **Contact sheet reviewed with no unexplained errors on screen.** Open `recording/out/<name>-<ver>-sheet.png` (and `-sheet-2.png`, ...). For every error-looking text (`not found`, `No tool named`, `command not found`, `denied`, a stack trace, a retry) there is an `explain` caption visible on the same or the preceding frames. Any unexplained one fails the gate: add an explain step or fix the cause (for example, add the missing interpreter link to the image), then re-record.
5. **Captions never cover the terminal typing line.** In the contact sheet and in two or three full-size frames of each terminal act (`ffmpeg -ss <t> -i X.mp4 -frames:v 1 f.png`), the prompt line being typed and the command output end above the caption bar. A caption over text fails the gate: check `reserveBottomPx` was not overridden, then re-record.
6. **Fast-forward is used for agent waits over 20 s.** Every segment where the agent works or a build/rollout runs for more than 20 seconds of real time is inside `fastForward(...)`/`normalSpeed()` (or `fast_forward:` in the storyboard), shows the "sped up" badge, and has a caption saying what is happening. The log of the take (`timeline/<act>.json` `ff` array) lists those segments.
7. Redaction clean: `npx rdk redact recording/out` rc 0, and nothing sensitive on any frame of the sheet.

Failures are reported with the failing item number and the frame time.
