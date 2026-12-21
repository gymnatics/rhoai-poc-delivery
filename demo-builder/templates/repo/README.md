# {{Demo title}}

{{Two sentences: what it shows, for whom.}} Built around a fictional company (default "Acme Bank", `--brand` to change).

## What it shows
| Step | Proof point | Feature | Tier (RHOAI x.y) |
|---|---|---|---|

## Prerequisites
RHOAI {{x.y}} with {{components}}, {{operators}}, {{GPU}}, {{IdP}}. Workstation: `oc`, `kustomize`, `envsubst`.

## Quick start
```bash
oc login ...
./deploy.sh --brand "Contoso Finance"     # or no --brand for Acme Bank
verify/verify.sh                          # all PASS before every session
```
Reset between runs: {{reset command}} · Teardown: `cleanup/cleanup.sh`

## Layout
| Path | Contents |
|---|---|

## Support matrix
See [COMPATIBILITY.md](COMPATIBILITY.md). Recordings are kept outside GitHub.

## License
Apache License 2.0.
