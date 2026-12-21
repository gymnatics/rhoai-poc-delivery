# Demo-specific lessons (PoC lessons: lessons-learned.md)

- **Turning a PoC into a demo is mostly removing assumptions:** hard-coded cluster URLs, namespaces, customer names,
  a shared kubeconfig path, a fixed brand. Detect URLs from the `oc` login, make the brand a deploy option, keep
  per-cluster values on the cluster (labelled Secrets/ConfigMaps) or in `~/.local/state/<name>/`, never in the checkout
  (the toolkit deletes its temp clone after every run).
- **Generated run sheets beat static ones:** render the run sheet per cluster (fill URLs at setup) so links work
  wherever it is deployed.
- **Budget- and window-based demos need a fresh resource per run** (e.g. a new budget subscription), otherwise the
  second run starts already over the limit.
- **A demo app is worth it when the audience is non-technical**, but keep the measured notebooks as the evidence and
  the fallback; label the app sample code.
- **Customer-facing behaviour changes the demo:** when the model writes placeholders or invents facts, fix the prompt
  (give it the facts it needs) rather than masking the symptom; re-record affected videos.
- **Keep the deploy thin.** Logic in scripts beyond apply + wait makes ArgoCD adoption and debugging harder.
- **Pin images to what the installed RHOAI ships.** Upstream installer configs can pin digests that were never
  published (OpenShell `main` → "manifest unknown"). Read the operator CSV `relatedImages` at deploy time and keep the
  release's digests as the offline fallback.
- **Check the CLI's real behaviour, not its exit code.** `openshell status` exits 0 with no gateway configured; detect
  the state you need (`gateway list`) and fail loudly when it is missing.
- **Client-credentials logins expire fast.** Keycloak access tokens default to 5 min and that flow has no refresh
  token: re-login automatically (non-interactive) before calls, in scripts and in the presenter shell.
- **Prove isolation by behaviour.** A product build may not log what the docs say (no Landlock line in RHOAI 3.6);
  show a world-readable path that is readable outside the sandbox and denied inside it.
- **Keycloak realm imports are create-only.** Delete the `KeycloakRealmImport` CR after Done=True, treat the realm as
  an imperative step, delete it imperatively on cleanup; never touch the realm that backs cluster login. Watch the
  Keycloak pod during the import (it did not restart on RHBK 26.4).
- **OLM channel deprecations vs support matrices disagree.** Pick the channel by cluster version and say why in
  COMPATIBILITY.md (Agent Sandbox: `stable` GA needs OCP 4.22.26+, `preview-0.9` deprecated but documented for older).
- **Run shellcheck locally before the first push** and avoid `pwd=`-style keys in tests: GitGuardian flags them as
  generic passwords even when the local hook passes.
- **Presenter helper scripts get sourced from zsh on macOS.** Use `${BASH_SOURCE[0]:-$0}`.

