# Decisions: {{demo name}}   (gitignored, local only)

One line per decision, newest last. Format:

`- YYYY-MM-DD <decision, with the reason in the same line> (user)` or `(live)`; no marker = decided by the build agent from research.

Provenance markers:
- `(user)`: the user chose or approved it in the session.
- `(live)`: learned from a live run on the build cluster (a fix, a measured time, an observed behaviour).
- none: taken from research or docs; say the source in the line.

Write the reason, not just the choice. Record flaky steps and their fallbacks here and in the run sheet. Never put hostnames, tokens or customer names in a line.

## Example lines

- 2026-12-21 Audience Security/CISO; 5-8 min video; captions + highlights, no narration. (user)
- 2026-12-21 Agent is OpenCode calling gpt-oss-20b via RHOAI MaaS, fully on-cluster: avoids external keys and makes the credential story use the MaaS token. (user)
- 2026-12-21 Agent Sandbox Operator channel `preview-0.9`: cluster is OCP 4.22.25 and `stable` GA is documented for 4.22.26+ only; revisit when the cluster is newer.
- 2026-12-21 Images are resolved from the installed RHOAI CSV `relatedImages`; the upstream main digests are unpublished ("manifest unknown"); fallback digests are the 3.6.0 ones. (live)
- 2026-12-21 Client-credentials tokens expire after 5 min with no refresh token: re-login automatically when older than 4 min, in the CLI wrapper and the presenter shell. (live)
- 2026-12-21 Verify proves isolation by behaviour (a world-readable path is readable outside the sandbox, denied inside), because the RHOAI 3.6 build prints no Landlock log line. (live)
- 2026-12-21 Captions explain on-screen error-looking text with `kind: explain` captions that are true for every take, after a viewer read "File not found" as a failure. (user)
- 2026-12-21 Full deploy 247 s, idempotent redeploy 157 s, verify 120 s, cleanup 83 s; verify 24/24 PASS. (live)
