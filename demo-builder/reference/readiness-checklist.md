# Demo readiness checklist (gate before recording and before publishing)

## Works anywhere
- [ ] Fresh cluster or namespace: deploy from the README alone, no hand edits; URLs detected from the `oc` login.
- [ ] `-n NS` and `--brand` work; nothing hard-codes a cluster domain, namespace or customer name.
- [ ] Works when the toolkit runs it from a temp clone: `scripts/deploy-external-demo.sh <name> --dry-run` and a live `--verify` pass; no state written to the checkout.
- [ ] Prerequisites checked up front with a clear message (DSC components, operators, GPU, model, IdP).
- [ ] Re-running `deploy.sh` changes nothing when nothing changed (idempotent; no rebuild, no restart). Evidence: the idempotency snapshot in `bin/reliability.sh` output (part-of Secrets uid/resourceVersion, pod uid/restarts, Helm revision +1 at most).

## Survives a live session
- [ ] `bin/reliability.sh <repo> --context C --cycles 3` passed (timed cleanup → deploy → verify, three times); the step times are in its `timings.tsv`.
- [ ] Zero leftovers after cleanup: the leftovers check in the `bin/reliability.sh` output is empty (labelled objects plus `tests/live/leftovers.txt` patterns).
- [ ] The `COMPATIBILITY.md` row is filled from the COMPATIBILITY row draft that `bin/reliability.sh` prints (versions, verify PASS/total, timings).
- [ ] Every state-changing step has a reset that takes minutes.
- [ ] `deploy.sh verify` covers every proof point with behavioural checks and is all PASS (TSV, exit 1 on FAIL).
- [ ] Logins renewable in one command (they expire after about a day); demo users documented.
- [ ] Known flaky steps listed in the run sheet with their fallback.

## Honest
- [ ] Every feature on screen has its tier in `demo.yaml`, the README and the talk tracks; DP features approved by the user.
- [ ] Sample apps labelled sample code; captions describe current product behaviour (no captions about bugs).
- [ ] Numbers quoted in talk tracks reproduce on every run.

## Clean
- [ ] `scan-public.sh` clean: no customer names, cluster hostnames, credentials, personal paths, real email domains.
- [ ] Videos checked frame by frame (contact sheet `<name>-<ver>-sheet.png` from `rdk render`): nothing sensitive on screen, no blank stretches, charts drawn.
- [ ] Contact sheet shows no unexplained errors on screen: every `not found`, `No tool named`, `command not found`, denial or retry has an `explain` caption, or its cause is fixed.
- [ ] Captions never cover the terminal typing line: the prompt line and command output end above the caption bar in full-size frames of every terminal act.
- [ ] Agent waits over 20 s are fast-forwarded with the "sped up" badge and a caption that says what is happening.
- [ ] `deploy.sh cleanup` removes everything it created (incl. cross-namespace objects) and restores cluster-wide settings from what it recorded on the cluster.
- [ ] `PRD.md`, `Decisions.md`, secrets and recordings are gitignored; `npx rdk redact --tracked` clean.

## Wired in
- [ ] toolkit-ops specs (`check-demos.sh --demo <name>` PASS), demo-test-matrix row, compat-tracker rows for TP/DP.
- [ ] `COMPATIBILITY.md` and README support matrix updated for the versions tested; repo tagged.
