# Milestone plan

Direction approval: pending. Current milestone: pending. Base commit: pending.

## Milestones

| ID | User-visible outcome | Acceptance IDs | Status |
| --- | --- | --- | --- |
| M1 | Tested vertical slice, clean setup, usable preview | Pending | Proposed |

Keep milestones reviewable. One may span several 60-minute runs; checkpoint
at each run's end and wait for user direction to continue.

Before implementation, independent QA derives acceptance, negative, boundary,
and polish cases from the approved spec in `QA.md` without reading implementation.
Record that QA revision and any unresolved specification questions here.

## Current milestone task graph

| Task | Dependencies | Owned files / interfaces | Worker + worktree + branch | Acceptance / commands | Status |
| --- | --- | --- | --- | --- | --- |
| T1 | None | Scaffold and shared contracts | Coordinator | Pending | Proposed |

The coordinator alone updates this plan. Agree on shared interfaces first.
Parallel tasks must be independent; serialize lockfiles, schemas, shared config,
and overlapping files. Each worker records evidence and its resulting commit
in `.factory/tasks/<task-id>.md`. Use unique ports and data per worktree.

## Integration and review

- Milestone integration branch and base commit:
- Ordered worker commits to integrate:
- Full regression command and result on the combined branch:
- Independent QA cases/execution in `QA.md`:
- Fresh reviewer and blocking findings in `REVIEW.md`:
- Preview path/URL and human feedback:
- Human merge approval: pending.
