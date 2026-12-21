# Demo-specific lessons (PoC lessons: lessons-learned.md)

- **Turning a PoC into a demo is mostly removing assumptions:** hard-coded cluster URLs, namespaces, customer names,
  a shared kubeconfig path, a fixed brand. Detect URLs from the `oc` login, make the brand a deploy option, keep
  per-cluster values in a gitignored config (`config/demo.env`) and teardown originals in `.state/`.
- **Generated run sheets beat static ones:** render the run sheet per cluster (fill URLs at setup) so links work
  wherever it is deployed.
- **Budget- and window-based demos need a fresh resource per run** (e.g. a new budget subscription), otherwise the
  second run starts already over the limit.
- **A demo app is worth it when the audience is non-technical**, but keep the measured notebooks as the evidence and
  the fallback; label the app sample code.
- **Customer-facing behaviour changes the demo:** when the model writes placeholders or invents facts, fix the prompt
  (give it the facts it needs) rather than masking the symptom; re-record affected videos.
- **Keep the deploy thin.** Logic in scripts beyond apply + wait makes ArgoCD adoption and debugging harder.
