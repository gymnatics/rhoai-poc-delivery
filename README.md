# rhoai-poc-delivery

A Claude Code skill (`poc-delivery/`) for running customer proofs of concept on Red Hat OpenShift AI, from the
requirements sheet to the results report, plus the tools that made the first one work.

| Phase | What you get |
|---|---|
| Intake and plan | Scope mapping from the requirements sheet, support-tier fact-check, plan template |
| Build | Shared-cluster rules, idempotent deploy helpers, credentials kept on the cluster (`refresh-logins.sh`) |
| Measure | Held-out test sets, result files, a NeMo Guardrails evaluation harness (`eval/harness.py`) |
| Evidence | Playwright recorder: 1080p, captions, real-time stopwatch, fast-forward, blank-frame trimming |
| Hand-over | Run-sheet HTML template (timers, Logins table, fallbacks), presenter kit and team zip builder |
| Report | Report outline and a number-by-number fact-check checklist |

`poc-delivery/reference/lessons-learned.md` lists what went wrong in a real RHOAI 3.5 PoC and what to do instead.

## Install

```bash
git clone https://github.com/gymnatics/rhoai-poc-delivery.git ~/rhoai-poc-delivery
ln -s ~/rhoai-poc-delivery/poc-delivery ~/.claude/skills/poc-delivery
```

Then ask Claude Code to "start a PoC" or type `/poc-delivery`.

Companion pieces: the `rhoai-knowledge` and `toolkit-ops` skills (support tiers, cluster checks) and the demo repo
[rhoai-ai-governance-demo](https://github.com/gymnatics/rhoai-ai-governance-demo) (ready-made AI governance
scenarios with a configurable fictional bank).

Tools need `oc`, `python3`, `ffmpeg`, Node 20+ (recordings: `cd poc-delivery/scripts/recordings && npm install &&
npx playwright install chromium`).

## Keeping customer data out

`poc-delivery/scripts/scan-public.sh` checks a repo before you push: credentials, personal paths, real email domains,
and the customer or cluster names listed in `~/.config/poc-delivery/blocklist.txt` (kept outside any repo).

## License

Apache License 2.0. See [LICENSE](LICENSE).
