# Current run / handoff

- Milestone and acceptance IDs:
- Status: NOT STARTED
- Started at / 60-minute deadline / time remaining:
- Repository, branch/worktree, base commit, current commit:
- Existing user edits to preserve:
- Product direction approval reference:

## Work and decisions

- Changes this run:
- Decisions and approved assumptions:
- Worker owners / worktrees / branches / handoffs / commits / integration state:
- Active services: command, confirmed PID identity, port, owning task/worktree:

## Verification evidence

| Command | Working directory | Result + exit code | Evidence / acceptance IDs |
| --- | --- | --- | --- |
| Full verifier | Repository root | Initially BLOCKED: no product checks | None |

Record baseline failures separately from failures introduced this run. Required
checks stay blocked until executable, or explicitly not-applicable with matching
reviewed policy/registry reasons. Record the human policy-review reference.
Record failing-then-passing regression evidence for bug fixes.

## Review and resume

- Reviewer and findings: see `REVIEW.md`.
- Remaining risks, blockers, and questions:
- Files/commands needing rechecking after the last change:
- Exact next action (one concrete task):
- Stop reason: acceptance met / time expired / blocker / user decision needed.

## Interrupted-run recovery

Read actual state before continuing: `git status --short --branch`,
`git worktree list --porcelain`, and
`pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -ProjectRoot .`.
Inventory staged/untracked/user edits, branch tips, active worker ownership, and
handoffs. Preserve all unfinished work; never auto-reset, clean, overwrite,
merge, or delete worktrees. Confirm PID identity/command and service ownership
before stopping a task service. For an unknown listener, use a free port and
update tests/preview URL. Stale PIDs are not authority to kill a process.
Reconcile the intended branch and next bounded action; with direction to resume,
rerun affected checks and the final full gate. Retain interrupted evidence.
