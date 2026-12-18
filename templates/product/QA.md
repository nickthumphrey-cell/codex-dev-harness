# Independent acceptance and QA

- Approved `SPEC.md` revision / approval reference: pending.
- Case author and date: pending.
- Independence: pending (derive initial cases from approved spec before reading
  implementation; label coordinator-derived cases if no independent agent exists).
- Supported platform/environment and fixture assumptions: pending.

## Cases derived before implementation review

| Case | Acceptance ID | Setup / input / action | Expected observable result | Layer / check ID | Risk |
| --- | --- | --- | --- | --- | --- |
| QA-01 | AC-01 | Pending concrete normal journey | Pending | Pending | Required |

Add negative, boundary, permission, persistence/restart, failure/recovery, and
polish cases according to the approved product. Capture questions or missing
spec behavior before letting implementation choices answer them. Cases are not
executed evidence; keep expected results separate from observed results.

## Execution after implementation

| Case | Commit / environment | Actual result | Pass / fail / blocked | Evidence / finding |
| --- | --- | --- | --- | --- |
| QA-01 | Pending | Not run | Blocked | Pending implementation |

Record exact commands and exit codes, manual observations, and evidence paths.
After initial derivation, QA may inspect implementation and challenge coverage.
Add newly discovered cases with their source/date rather than implying they were
independent initial cases. Rerun affected cases after fixes and record full gate
evidence in `REVIEW.md`. Unexecuted cases remain blocked.
