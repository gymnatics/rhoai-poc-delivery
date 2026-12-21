# scribe-presenter

**Purpose:** After the storyboard exists (and ideally after a take has been reviewed), write the presenter material: per-cluster run sheet content, and the 5, 15 and 45 minute talk tracks. Each step gets expected output and a fallback.

**Agent type:** `sonnet-scribe`.

**Required inputs**

| Placeholder | Meaning |
|---|---|
| `{{DEMO_NAME}}` | demo name |
| `{{REPO_DIR}}` | local demo repo |
| `{{STORYBOARD}}` | output of `npx rdk runsheet` (Markdown table: act, step, kind, caption, proof point, expect, fallback) |
| `{{PRD_PATH}}` | approved PRD: audience, proof points, honesty constraints, on-screen noise |
| `{{FACTS}}` | pasted facts: commands the presenter types, reset command, flaky steps and their fallbacks, measured timings, login/user names (no passwords), URLs as `<apps-domain>` placeholders |
| `{{TEMPLATES}}` | paths of `templates/run-sheet.html` and `templates/talk-tracks.md` in the skill folder |
| `{{OUT_DIR}}` | where to write, normally `{{REPO_DIR}}/docs/presenter/` |

**Include:** `prompts/_constraints.md` under "Constraints".

## Brief

Write the presenter material for `{{DEMO_NAME}}` into `{{OUT_DIR}}`, from the storyboard table below and the facts. Read `{{TEMPLATES}}` first and follow their structure and tone. Use only the facts given; where one is missing write `TODO(<what is missing>)`.

Storyboard:
{{STORYBOARD}}

Facts: {{FACTS}}

Produce:

1. **Run sheet** (Markdown, one table row per storyboard step): what to do, the command to type or the click, expected output, fallback if the take differs, and the "reset before the next take" command. Steps with `kind: explain` are marked "context caption, nothing to do". Hostnames are `<apps-domain>` placeholders; the per-cluster values are filled by the demo's setup, not written here.
2. **Talk tracks** for 5, 15 and 45 minutes from the PRD proof points. The 5 minute track covers only the "wow" moment and the close. The 15 minute track adds each proof point with its evidence. The 45 minute track adds the architecture, the prerequisites and a Q&A section. Each track lists what to say, what is on screen, and the time budget per section; the times add up to the track length.
3. **"Things on screen a viewer may misread"**: copy the PRD's "On-screen noise to explain" items, each with the one-sentence explanation the presenter says live and the matching explain caption id from the storyboard. Mark any item with no explain step `TODO(explain caption for <item>)`.
4. **Flaky steps**: each with its fallback and the measured time from the facts. Agent (LLM) steps are marked "output varies per take: do not quote the model's words; point at the scripted proof step that follows".

Rules: numbers quoted in a talk track must come from the facts; if a number is not there, write `TODO(measured value)`. Say the support tier of every feature the first time it appears. Do not make claims the PRD's honesty constraints forbid. No marketing language. Do not touch any file outside `{{OUT_DIR}}`.

## Report format

1. Files written, one line each.
2. Every `TODO(...)` left.
3. Explain-noise items without an explain caption.
4. Contradictions between the storyboard, the PRD and the facts, quoted.
