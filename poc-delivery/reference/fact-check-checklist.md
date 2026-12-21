# PoC report fact-check checklist

Work through the report top to bottom with the result files open. Record every finding as: claim, evidence, verdict
(correct / fix / no evidence), suggested wording.

## Sources of truth (in this order)
1. Result files: CSV/JSONL in `reports/`, executed notebooks, recorded videos (step captions, stopwatch).
2. The run log in the PoC plan (date and values per run).
3. The runbook / run sheet (secondary: may be out of date).
4. Never memory or earlier drafts.

## Numbers
- [ ] Every measured value matches a result file or a logged run; ranges cover all runs (e.g. re-recorded takes).
- [ ] Totals and percentages recomputed (chargeback totals, recall, false-positive rates, overshoot).
- [ ] Small-sample confidence bounds recomputed, method stated (one-sided vs two-sided Clopper-Pearson).
- [ ] Counts that are claimed (steps, prompts, types) counted from the source (recording captions, dataset files).
- [ ] Dataset sizes and composition match the files (e.g. how many "normal" prompts, and whether any normal prompt also leaked).
- [ ] Misses and false positives described from the result file, with the actual example.

## Claims and wording
- [ ] Each result's cause is right (guardrail behaviour vs model behaviour, e.g. invented placeholders).
- [ ] Test conditions are exact ("24 calls, 8 at a time", "a model outside its subscription").
- [ ] "Measured on" dates cover every run.
- [ ] Coverage: "the N scenarios covered in this report", not "all"; rows owned by other teams and missing Mandatory
      rows identified against the requirements sheet; scope changes recorded in sheet comments respected.

## Support tiers
- [ ] Every capability row has a tier on the exact version and architecture, with a source (release notes / supported configurations).
- [ ] Adjacent products used are listed (e.g. OpenTelemetry, user-defined alerting) with their tier.
- [ ] Sample code (demo apps, portals) labelled as sample code, not product.
- [ ] Technology Preview items named explicitly; nothing implied GA that is not.

## Form
- [ ] Checklists rendered as bullets, not unchecked boxes.
- [ ] Contents page numbers updated after edits.
- [ ] Version label and revision table match the document's state (draft vs release).
- [ ] No internal names, cluster hostnames or credentials in the customer document.
