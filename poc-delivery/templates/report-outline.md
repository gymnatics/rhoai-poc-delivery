# {{Customer}} · {{Programme}} PoC Results (outline)

Write for the customer's decision makers first, their architects second. Every claim is measured, sourced, or labelled.

**Cover:** customer, title, "{{scope}} on Red Hat OpenShift AI {{x.y.z}}", prepared by, date, version, RFI/RFP reference.
**Document release** (revision table) · **Key contacts**

## Executive summary
One sentence on what ran ("The N scenarios covered in this report ran end to end on ... and each produced a measured
result"), then one bullet per RFI area answering the RFI's own question with the headline number. Close with the
data/language limits and the proposed next step.

## Section 1 · Scope, environment and method
- Scenarios covered (IDs); areas outside this report.
- Set-up table: platform, infrastructure, model, identity, guardrails, usage/budgets, audit, test data.
- Architecture diagram with a one-line caption.
- Method: measured on {{dates covering every run}}; evidence in the appendix; held-out set for detection results;
  no customer data.

## Section 2 · Results by area (repeat per area)
*RFI question: {{verbatim}}*
One-sentence answer with the headline number.
| Scenario | What was shown | Measured result | Status (RHOAI x.y.z) |
Bullets for per-type breakdowns, misses and their causes, confidence bounds (method stated), and what was out of scope.

## Section 3 · Feature maturity (J7)
| Capability | Used in | Status |  (include adjacent products and sample code rows; state version and architecture; sources)

## Section 4 · From PoC to production
Three to five design steps, each tied to something the PoC showed (language, policy binding per application, log
hygiene, grounding answers in approved content, ...).

## Next step
One concrete decision for the customer, what Red Hat does, and what follows that decision.

## Appendix · Test data and evidence
| Test set | Content | Used for |  ·  | Evidence | Scenarios |  ·  "All evidence is available on request."
