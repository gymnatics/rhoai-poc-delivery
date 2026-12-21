# Shared constraints (include verbatim in every brief)

Subagents start with no context. Paste this block into the brief, under a heading "Constraints". Do not summarise it.

## Code and portability
- Shell scripts run on bash 3.2 (macOS `/bin/bash`) and on Linux bash. No `mapfile`, no associative arrays, no `${var,,}`, no `|&`.
- Anything that differs between macOS and Linux (`sed -i`, `date`, `base64 -d`, `sha256sum` vs `shasum`) goes through a small helper, not inline.
- Presenter scripts that people `source` must work in zsh and bash: use `${BASH_SOURCE[0]:-$0}`.
- `shellcheck -S warning` must be clean on every `*.sh` you touch. Run it before you report.

## Manifests
- No inline YAML in scripts (no heredoc that emits a manifest, no `echo` of YAML).
- No `envsubst` on manifests. Manifests are kustomize (base plus overlays) so ArgoCD can render them.
- Cluster-specific values go into a temp file built with `yq` (Helm values, a generated overlay), never into a file in the checkout. Change the namespace with `kustomize edit set namespace` on a temp copy, never with `sed`.

## Secrets
- Secret values travel only through environment variables or stdin. Never on a command line (argv), never printed, never in an error message, never in a log.
- Generated secrets (passwords, keys, cookie secrets) are stored in cluster Secrets labelled `app.kubernetes.io/part-of: <demo name>`. The checkout and `~/.local/state/<name>/` hold no secret values.
- Tests build secret-looking values at runtime (string concatenation) so no literal sits in a file.

## Cluster and git
- Do not mutate a cluster (`oc apply|delete|patch|create|scale|start-build|rollout`, `helm install|upgrade|uninstall`) unless this brief says so and names the context. Read-only `oc get|describe|logs` is allowed when the brief names a context.
- Never `git push`, merge, tag, or create a release. Never `gh pr merge`. Stay on the branch you were given; do not switch branches.
- Never use `--no-verify`. If the pre-commit hook blocks a false positive (40+ characters of `[A-Za-z0-9/+=]` near the word "secret" or "key"), split the string; do not bypass the hook.
- Commit only if the brief says so. Never commit `PRD.md`, `Decisions.md`, recordings, `docs/test-reports/` or `recording/.auth/`.

## Content
- No real cluster hostnames, tokens, API keys, customer names or personal paths in files, comments, tests, commit messages or output you quote back. Use `<apps-domain>`, `apps.example.com`, `attacker.example`.
- Avoid literals that GitGuardian reads as a generic password: no `pwd=`, no `password=` or `password: "..."` with a value, no `token=<long string>`. In tests, build such values at runtime.
- Plain, direct prose. No marketing language. Do not invent facts: if a needed fact is missing, write `TODO(<what is missing>)` and say so in the report.

## Reporting
- Report failures faithfully: quote the failing command and the exact error line. Never write "should pass".
- Verify by behaviour, not by log lines or exit codes alone (see the lessons in the brief).
- If a verify step fails and the cause is outside the files this brief lets you touch, STOP. Do not work around it, do not edit other files. Report what failed, the exact output, and what you think is the cause.
- List every file you changed, one line each, and every TODO you left.
