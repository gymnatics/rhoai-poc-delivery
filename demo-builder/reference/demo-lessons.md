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
- **Terminal recordings wait for the prompt, never for a fixed time.** The presenter shell runs several `oc` calls before
  its first prompt and each command ends when the prompt returns. Stamp the prompt (a counter bumped from
  `PROMPT_COMMAND`, invisible on screen), wait for the first stamp (up to a minute), and make `run` return only after the
  next one. Fixed waits typed the next command into a busy shell. The kit does this in `openTerminal`/`run`; keep
  `recording/term.rc` free of recorder code.
- **Proof steps in a recording are deterministic scripted commands.** LLM output differs on every take, so a caption
  or a verify check that depends on what the model said breaks. Script the proof (a denied write, a table of denied
  events, a policy diff); let the agent segment be context, captioned with what the setup guarantees.
- **Discover dashboard selectors with `rdk snap` before writing a spec.** Selectors written from memory failed on
  the real UI; snapshots (PNG + aria tree) of the live pages give the roles and text to use. Use a soft highlight for
  elements that may be absent so a missing one skips the box instead of failing the act.
- **Run live steps one `--only` at a time with a watcher.** A step that waits on an image pull or a crash looping pod
  looks like a hang. Watch for `ImagePullBackOff`, `ErrImagePull`, `CrashLoopBackOff`, `CreateContainerConfigError` and failed
  builds, and stop on the first state change that is an error. Fix in the repo, never by hand on the cluster.
- **Captions must not cover what the viewer needs to read.** Terminal text was drawn under the caption bar, hiding the
  line being typed. The terminal reserves the caption strip at the bottom of the frame (kit `CAPTION_STRIP_PX`), so text
  never renders there; check a few full-size frames of each terminal act.
- **Explain error-looking noise with `explain` captions.** Agents probe for files ("File not found"), models call tools
  the agent lacks ("No tool named search"), and images lack interpreters ("python: command not found"). A viewer reads
  these as failures. Fix the cause when it is cheap (add the interpreter link), and otherwise add a `kind: explain` caption
  that is true for every take. Review the contact sheet for unexplained errors before publishing.
- **Fast-forward long agent segments, do not cut them.** Waits over 20 seconds (agent working, build, rollout) are
  sped up at render time with a visible "sped up" badge and a caption that says what is happening; cutting hides that the
  agent really took that long.
- **Agent images need the interpreters and tools the agent shells out to.** Link `python3` and `python` to the versioned
  interpreter (the network policy still sees the real `/usr/bin/python3.12` path) and ship `ripgrep` (`rg`) for coding
  agents that search with it. UBI minimal has neither.
- **Playwright wipes its `outputDir` at the start of every run.** If it is `recording/out/raw`, the raw act videos are
  deleted. Use `./recording/out/pw-results`, and set the test timeout to minutes (acts run for minutes; the default 30 s
  kills them). The kit fixture now errors when `outputDir` is or contains the raw directory.
- **An agent demo needs its own MaaS subscription.** The free tier allows about 100 tokens a minute, which an agent
  uses up in one prompt. Create a demo-owned subscription with a realistic limit, mint the key into a labelled Secret,
  and delete both on cleanup.

