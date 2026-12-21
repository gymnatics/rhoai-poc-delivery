# {{Customer}} PoC: {{team}} delivery plan

**Prepared:** {{date}}. Internal working plan, not customer-facing.
**Scope:** rows {{IDs}} of `{{requirements sheet}}` owned by {{team}}. Rows owned elsewhere and rows with no owner: section 5.
**Cluster:** {{API URL}} ({{dedicated / shared with ...}}). OCP {{x.y}}, RHOAI {{x.y.z}}, GPUs {{type × n}}.
**Tier sources:** {{rhoai-knowledge snapshot date; live docs checked on ...}}.

## 1. What is already on the cluster
| Component | State | Owner | Notes |
|---|---|---|---|

## 2. Scope decisions (from the intake checkpoint)
- Environment: {{shared: additive only, prefix `<slug>-`, label `app.kubernetes.io/part-of=<slug>`}}
- Data: {{synthetic, fixed seed}} · Language: {{...}} · Third-party models: {{...}} · Deadline: {{...}}

## 3. Plan per row
| Row | Status | Scenario | Approach (components) | Tier | What is measured, how | Evidence | Risks |
|---|---|---|---|---|---|---|---|

## 4. Build order and resets
1. {{...}}
Resets needed before each live run: {{...}}

## 5. Rows outside this plan
| Row | Status | Owner | Note |
|---|---|---|---|

## 6. Feature maturity (J7)
| Capability | Rows | Tier | Source |
|---|---|---|---|

## 7. Sources
- {{deep links with lastModified}}

## 8. Progress log (every measured run: date, values, file)
| Date | Row | Result | Evidence file |
|---|---|---|---|
