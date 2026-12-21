# Demo readiness checklist (gate before recording and before publishing)

## Works anywhere
- [ ] Fresh cluster or namespace: deploy from the README alone, no hand edits; URLs detected from the `oc` login.
- [ ] `-n NS` and `--brand` work; nothing hard-codes a cluster domain, namespace or customer name.
- [ ] Works when the toolkit runs it from a temp clone: `scripts/deploy-external-demo.sh <name> --dry-run` and a live `--verify` pass; no state written to the checkout.
- [ ] Prerequisites checked up front with a clear message (DSC components, operators, GPU, model, IdP).
- [ ] Re-running `deploy.sh` changes nothing when nothing changed (idempotent; no rebuild, no restart).

## Survives a live session
- [ ] deploy → verify → demo → reset → demo passed three times in a row; step times recorded.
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
- [ ] Videos checked frame by frame (contact sheet): nothing sensitive on screen, no blank stretches, charts drawn.
- [ ] `deploy.sh cleanup` removes everything it created (incl. cross-namespace objects) and restores cluster-wide settings from what it recorded on the cluster.
- [ ] `PRD.md`, `Decisions.md`, secrets and recordings are gitignored; `npx rdk redact --tracked` clean.

## Wired in
- [ ] toolkit-ops specs (`check-demos.sh --demo <name>` PASS), demo-test-matrix row, compat-tracker rows for TP/DP.
- [ ] `COMPATIBILITY.md` and README support matrix updated for the versions tested; repo tagged.
