# planner-diagnose

**Purpose:** A live step, reliability cycle or recording failed. Find the root cause from the failure bundle and write a minimal fix plan. Read-only; the main thread applies or delegates the fix.

**Agent type:** `opus-planner`.

**Required inputs**

| Placeholder | Meaning |
|---|---|
| `{{DEMO_NAME}}` | demo name |
| `{{REPO_DIR}}` | local demo repo |
| `{{FAILURE_BUNDLE}}` | directory written by `bin/live-steps.sh` or `bin/reliability.sh` on failure: failing step, masked logs, watcher events, `oc get events`, pod states, last verify TSV |
| `{{PLAN_PATH}}` | the build plan the step came from |
| `{{KUBE_CONTEXT}}` | read-only cluster context (omit if none allowed) |
| `{{DIAGNOSIS_PATH}}` | where to write the diagnosis, e.g. `~/.claude/plans/{{DEMO_NAME}}-diagnosis-<n>.md` |

**Include:** `prompts/_constraints.md` under "Constraints".

## Brief

The step described in `{{FAILURE_BUNDLE}}` failed for the demo `{{DEMO_NAME}}` (repo `{{REPO_DIR}}`, plan `{{PLAN_PATH}}`). Diagnose it. You may read the repo, the bundle, and (read-only, `oc get|describe|logs` against `{{KUBE_CONTEXT}}`) the cluster. You change only `{{DIAGNOSIS_PATH}}`.

Work like this:

1. State the symptom in one sentence, quoting the first error line from the bundle verbatim.
2. Find the first thing that went wrong, not the last. Read the watcher events and `oc get events` in time order. Common first causes in these demos: `ImagePullBackOff`/`ErrImagePull` (digest never published, wrong pull secret, registry unreachable), `CreateContainerConfigError` (missing Secret or key), `CrashLoopBackOff` (read `oc logs --previous`), a build that failed (read the build log), an admission denial, a token that expired mid-run (short-lived client-credentials tokens), a step that assumed state from an earlier step.
3. Check real state, not exit codes. A CLI can exit 0 with nothing configured; confirm what exists.
4. Decide whether the defect is in the repo (fix in the repo, never by hand on the cluster), in a prerequisite (say what and what the user must approve), or in a verify check that proves the wrong thing (fix the check, not the symptom).
5. Distinguish "this take varied" from "this is broken": LLM output differs per run. If the failing check depends on model wording, recommend a deterministic proof step instead.
6. Write the minimal fix as a numbered list for an executor: file, change, verify command, expected output. Add the rollback if the live state is now dirty (what to clean, with exact commands for the main thread to run) and which step to rerun with `bin/live-steps.sh --only`.
7. If you cannot decide between causes, list the cheapest read-only check that separates them. Do not guess.

## Report format

1. Root cause in one sentence, with confidence (confirmed / likely / unknown).
2. Evidence: the quoted lines or object states that show it.
3. Fix plan (numbered, executor-ready) at `{{DIAGNOSIS_PATH}}`.
4. Cluster state to clean before retrying (commands for the main thread; none run by you).
5. Whether the PRD, `Decisions.md` or `demo-lessons.md` needs a new line (draft it).
6. Contradictions between the bundle and the plan, quoted.
