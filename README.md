# rhoai-poc-delivery

Two Claude Code skills for Red Hat OpenShift AI field work, sharing one set of tools:

- **`poc-delivery/`**: run a customer proof of concept, from the requirements sheet to the results report.
- **`demo-builder/`**: build a reusable public demo in its own repo, from the PRD to a tested, recorded demo that
  survives RHOAI upgrades (demo repo contract: `deploy.sh`, `demo.yaml`, kustomize manifests, verify/cleanup).

The tools live in `poc-delivery/scripts/`; `demo-builder/` links to them.

**poc-delivery** phases:

| Phase | What you get |
|---|---|
| Intake and plan | Scope mapping from the requirements sheet, support-tier fact-check, plan template |
| Build | Shared-cluster rules, idempotent deploy helpers, credentials kept on the cluster (`refresh-logins.sh`) |
| Measure | Held-out test sets, result files, a NeMo Guardrails evaluation harness (`eval/harness.py`) |
| Evidence | Playwright recorder: 1080p, captions, real-time stopwatch, fast-forward, blank-frame trimming |
| Hand-over | Run-sheet HTML template (timers, Logins table, fallbacks), presenter kit and team zip builder |
| Report | Report outline and a number-by-number fact-check checklist |

**demo-builder** (one call builds a demo): intake + PRD → research and tier check → offline build from the
`gymnatics/rhoai-demo-template` GitHub template → live build and 3-cycle reliability gate → recording with
`gymnatics/rhoai-demo-kit` and 5/15/45-min talk tracks → publish → registration in the RHOAI toolkit. Gates G1-G7 in
`demo-builder/reference/gates.md`; scripts in `demo-builder/bin/`; subagent briefs in `demo-builder/prompts/`.

`poc-delivery/reference/lessons-learned.md` lists what went wrong in a real RHOAI 3.5 PoC and what to do instead.

## Install

```bash
git clone https://github.com/gymnatics/rhoai-poc-delivery.git ~/rhoai-poc-delivery
ln -s ~/rhoai-poc-delivery/poc-delivery ~/.claude/skills/poc-delivery
ln -s ~/rhoai-poc-delivery/demo-builder ~/.claude/skills/demo-builder
```

Then ask Claude Code to "start a PoC" (`/poc-delivery`) or "build a new demo" (`/demo-builder`).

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
