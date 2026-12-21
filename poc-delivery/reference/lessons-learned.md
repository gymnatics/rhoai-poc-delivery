# Lessons learned (from a real RHOAI 3.5 PoC)

Each entry: what happened, then what to do. Grouped by phase.

## Environment and access
- **OAuth logins expire after about 24 h.** Scripts suddenly fail with `Unauthorized` on demo day. Run
  `refresh-logins.sh` first thing every day; it also refreshes the demo users' kubeconfigs.
- **Default kubeconfig pointed at a dead cluster.** Always use a per-PoC kubeconfig (`~/.kube/<slug>.kubeconfig`) and
  export it in every terminal.
- **Shared clusters:** a colleague's similarly named resources (e.g. `<slug>-guardrails` in another namespace) look like
  yours. Always pass `-n`, label everything you create, and never "fix" things you did not create without asking.
- **Operator upgrades waiting for approval** (e.g. a Service Mesh InstallPlan) must stay unapproved on a shared
  cluster; add a guard to `verify.sh`.
- **Platform dashboards can be broken by operator upgrades** (e.g. a monitoring Service selecting a label the pod
  lacks). Diagnose read-only, then ask before patching shared monitoring resources.

## Product behaviour worth knowing (RHOAI 3.5)
- **The LLM invents placeholders.** With a system prompt that mentions `[MASKED]`, the model wrote `[MASKED]` instead
  of a hotline number or a withdrawal limit it did not know. It looks like over-masking but is not the guardrail.
  Give the model the bank's public contact details in the prompt, say placeholders only stand for removed customer
  data, and add the bank's own values to the guardrail allow-list.
- **NeMo Guardrails:** more than one ConfigMap per config fails (render one self-contained ConfigMap); the server logs
  raw user input by default (keep audit records separately and masked; restrict log access); `enable-auth` must be set
  at creation; the route's auth proxy checks `get services`, not a specific resource name.
- **`oc get nemoguardrails`** can resolve to another vendor's CRD; use the full name `nemoguardrails.trustyai.opendatahub.io`.
- **Presidio flags banking acronyms (KTP, NIK) and product names as person names.** Keep a stoplist; include the
  bank's own brand words.
- **Dashboard deploy wizard** leaves a per-deployment config behind on deletion; the next deploy fails "already
  exists". Ship a reset script.
- **MaaS key list may show keys as "Inactive" although they work.** Check the API before believing the UI.
- **Budget alerts resolve on their own** when the measured window (e.g. last hour) drops below the threshold; the
  console lists only active alerts, so they "disappear". History stays in the receiver; route to email/Slack/ITSM
  for a durable record. For a live demo create a fresh budget subscription each time.
- **Token limits overshoot by ~25 %:** tokens are counted after each response and in-flight requests complete.
- **MLflow API caps one `search_traces` page at 500**; paginate.
- **MLflow OTLP export is configured in the client SDK, not on the server.** `OTEL_EXPORTER_OTLP_TRACES_ENDPOINT` alone
  sends traces only to the collector; add `MLFLOW_TRACE_ENABLE_OTLP_DUAL_EXPORT=true` to keep them in MLflow. Put the
  audit fields on the span as attributes so the SIEM copy carries them.

## Building and scripting
- **Deploy scripts must be idempotent.** Rebuilding and restarting on every run annoys presenters and risks breaking
  a working demo. Use `build_if_changed` / `roll_if_config_changed`.
- **`umask 077` inside an `if` leaks** to the rest of the script: files copied for a container build became unreadable
  (`Permission denied` in the build). Use `(umask 077; ...)` in a subshell, and `COPY --chown=1001:0` in Containerfiles.
- **`oc set data` has no `--from-env-file`**; pass `KEY=value` arguments. `|| true` hid the failure: print a warning instead.
- **A script that copies credentials from a cluster file may drop keys** it does not know (e.g. a session secret);
  deploy scripts should fall back to the value already on the cluster.
- **Running a script while it is being edited** gives bogus syntax errors; tell users to re-run.
- **Paths with spaces** ("Customer POC") break unquoted loops and `URL.pathname` (use `fileURLToPath`).
- **Streamlit "magic":** a bare `a if cond else b` expression renders the return object on the page. Use if/else statements.
- **zsh `echo ======`** fails (`=word` expansion); quote it.

## Measuring and reporting
- **Count exactly what you claim.** "8 dashboard steps" was verifiable from the recording's step captions; "manual
  review 27/30" had no file behind it. Numbers without a result file get flagged.
- **Recompute statistics** in the report (e.g. 37/37: one-sided 95 % lower bound 92.2 %, two-sided 90.5 %); state the method.
- **Dates:** the report's "measured on" must cover every run, including late additions.
- **Coverage claims:** "all N scenarios" breaks when other teams add theirs. Say "the N scenarios covered in this report".
- **Describe misses from the result file**, not memory (a C6 miss was described as "spelled out letter by letter"
  for weeks; the file showed the model simply returned the name).

## Recording
- **Captions go stale** when product behaviour or wording changes; re-record or re-caption, never leave a caption
  that describes a bug.
- **Blank white loading frames look broken**; the recorder trims them (`trim-blank.py`). Dark loading spinners are not
  trimmed: keep them short.
- **Charts render lazily**: wait for the chart canvases before captioning a dashboard.
- **Don't scroll after every step**: scroll only when the target is off screen (`scrollIntoViewIfNeeded`).
- **Show terminal output for API-driven steps** (split screen: terminal + receiver/UI) and fast-forward waits with a
  visible badge; the stopwatch must keep real time.
- **Modal tours** ("Welcome to ...") hide everything from automation: add a locator handler that closes them.
- **Console URL filters**: the alert list's `alerts=` filter needs `key=value` (`alertname=X`); a bare name matches nothing.

## Repos and sharing
- **Customer names leaked into a public repo twice**: once in a code comment mapping names, once in history after
  a "fix". Scan before every push with `scan-public.sh` (blocklist kept outside the repo); squash and force-push to
  clean history (the user runs it); GitHub may keep old commits reachable by ID for a while.
- **Synthetic data with real email providers** (gmail.com, outlook.com) can match real people; use example.com/.net/.org.
- **Commit as the GitHub noreply address** in public repos.
- **Long shell commands wrap** when the user pastes them; give short one-line commands.
- **A zip of a git working folder includes `.git`** and doubles in size; exclude it.
- **Invitations:** confirm GitHub usernames (people's handles differ from their names); withdraw wrong invites.
