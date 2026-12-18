# Product specification

Status: DRAFT. Supply an existing specification here or reference a local file.

## Outcome and constraints

- Product, target users, and primary problem:
- First useful journey and observable success:
- Explicit non-goals for the first release:
- Data sources, ownership, retention, accounts/roles, and permissions:
- Integrations, offline behavior, credentials, and privacy/security decisions:
- Target platforms, supported sizes/versions, and accessibility expectations:
- Performance/reliability expectations with measurable thresholds where relevant:
- Visual references and tone, or CLI/API conventions:
- Stack, budget, licenses, maintenance, and intended delivery constraints:
- Deployment is a separate authorized action.

## Acceptance criteria

Give each required behavior an ID before implementation. Replace the example
with product cases; it is a format, not an approved feature. Include failures,
empty states, permissions, persistence, and boundaries as relevant.

| ID | Given / when (concrete input and state) | Expected observable result | Evidence / check IDs | Priority |
| --- | --- | --- | --- | --- |
| AC-01 | Pending approved journey and input | Pending result the user can inspect | Pending automated check or explicit manual evidence | Required |

For example: "Given an empty list, when a valid item is saved, exactly one item
appears and remains after reload; a blank submission shows a useful error and
creates nothing." Supply the actual product rules, including edge cases.

## Polish acceptance

Specify inspectable outcomes rather than "make it polished." Remove or adapt
inapplicable rows with a reason. These criteria join the acceptance evidence.

| ID | Journey / state to inspect | Observable standard | Evidence |
| --- | --- | --- | --- |
| P-01 | Primary journey on supported platforms/sizes | No clipped controls or unreadable text; main action and result are clear | Pending screenshots or CLI/API examples |
| P-02 | Empty, loading, error, and success states | Clear next action; failures preserve user input when relevant | Pending observations |
| P-03 | Keyboard/focus or equivalent interaction | Required journey works with stated accessibility expectations | Pending observed journey |
| P-04 | Clean setup and first use | README commands produce the documented result from a clean checkout | Pending command results |

## Decisions and direction gate

| Question | Recommended default | User direction / approved assumption |
| --- | --- | --- |
| Stack and supported versions | Pending | Pending |

- Approved scope/technical direction/first milestone: pending.
- User approval message/reference: pending.
- Unresolved material decisions: pending.

Agents cannot approve this gate for the user. Routine choices inside an approved
direction need no repeated approval. After approval, independent QA derives cases
in `QA.md` before inspecting implementation; map required acceptance IDs to
`.factory/requirements.json` check IDs and explicit manual evidence.
