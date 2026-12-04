# Design Decision Records (ADRs)

**Override location**: `bridge-docs\bridge-overrides\` — workspace customisation, survives vendor updates.

Adapted from the upstream AI-DLC Domain Design stage (architecture options and ADR log). Application Design currently records *what* was designed but not *why*; this adds the why.

## When to write one

Record an ADR for every **significant** design choice made during Application Design (and, when they apply, Functional Design, NFR Design, Infrastructure Design). A choice is significant when it:
- picks between two or more viable approaches (component boundaries, where logic lives, sync vs async, which repo owns a rule or table);
- is costly or risky to reverse (schema changes, public API/DTO shape, money/ledger handling);
- constrains other units or repos.

Do not write an ADR for a single obvious option. Instead, add one line to the design document: "No significant decision — single obvious approach because {reason}."

**By profile**: `bugfix` — none (design stages are skipped). `standard` — only when a stage genuinely had more than one viable approach. `full` — Application Design always states either its ADRs or the "no significant decision" line.

## Architecture options block (when there is more than one viable approach)

Before finalizing the choice, show it to the user in the stage's questions/summary:

```
Decision: {what must be decided}
- Option A — {name}: pros / cons / reversibility
- Option B — {name}: pros / cons / reversibility
- Recommendation: {option} because {trade-off tied to the requirements, NFRs, or change rate}
```

The user chooses at the stage's approval gate — ownership stays with the user. Record the outcome as an ADR.

## ADR format

File: `{FEATURE_ROOT}\inception\application-design\decisions.md` — one file per feature, numbered sequentially. Design stages in Construction append to the same file under the same numbering, or write `{FEATURE_ROOT}\construction\{unit-name}\decisions.md` for a unit-scoped decision.

```markdown
## ADR-001: {short title}
- **Status**: Proposed | Accepted | Superseded by ADR-NNN
- **Context**: the forces and constraints that made a decision necessary
- **Decision**: what was chosen
- **Consequences**: resulting trade-offs, positive and negative
- **Alternatives Rejected**: the other viable options and why each was not chosen
- **Links**: requirement/story IDs, repos, tickets this affects
```

## Rules

- Alternatives Rejected is mandatory — an ADR without it is incomplete.
- Never rewrite an accepted ADR; supersede it with a new one and mark the old one `Superseded by ADR-NNN`.
- Mention `decisions.md` in the stage's completion message so the user sees it at approval.
- The `knowledge-base-builder` already reads a feature's artifacts; `decisions.md` is an additional source for `aidlc-docs\knowledge-base\decisions\{feature-name}.md` (no agent change needed).
