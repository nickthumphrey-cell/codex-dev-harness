# Product working agreement

- Read `SPEC.md`, `PLAN.md`, `TASK.md`, `TESTING.md`, and `QA.md` before editing.
  Source locations, stack, setup, and commands are pending; record verified values
  here at scaffolding. Do not inherit another product's assumptions.
- Get approval of product direction before implementation. Record concrete
  acceptance/polish criteria and the approval reference. Routine decisions inside
  that direction need no new gate; ask for material product decisions.
- Before implementation, an independent QA agent derives cases from the approved
  spec without reading implementation. Record cases in `QA.md`, then execute them
  against the result. Label coordinator-derived cases if independence is unavailable.
- One milestone per run, up to 60 minutes; use `/goal` when available for longer
  work. Record start/deadline, remaining budget, and stop reason in `TASK.md`.
  This budget is policy, not a whole-agent watchdog. Stop on blockers/time.
- Inspect Git status, preserve user edits, and use a task branch or worktree.
  Local commits may checkpoint intended files. No merge into `main`, push,
  deployment, spending, or external messages without user authorization.
- Delegate independent work when available. Each parallel writer needs a separate
  worktree/branch, owned files/interfaces, dependencies, and acceptance/checks.
  Shared-checkout subagents must be read-only. Serialize if isolation is unavailable.
  Never switch branches in another worker's checkout. Give each worktree separate
  ports, data, environment, dependencies, and build outputs.
- The coordinator owns `PLAN.md`, root `TASK.md`, `REVIEW.md`, and integration.
  Workers edit only owned files and `.factory/tasks/<task-id>.md`. Record owner,
  worktree/branch, base/result commits, checks/exits, service PIDs/ports, and next
  action in each handoff. Integrate serially and verify the combined branch.
- Loop: implement, check, fresh read-only review of complete diff and test gaps,
  fix, recheck. Full gate after the final integrated fix:
  `pwsh -NoProfile -File .factory/Verify.ps1 -Profile full` (PowerShell 7).
  Use `quick` during development. Pending/missing checks block completion.
- Review `.factory/checks.json` like executable code. Preserve required IDs and
  profiles in `.factory/requirements.json`; acceptance mappings follow the spec.
  Exclusions need matching specific reasons in both files and human policy review.
  Do not mask failures, silently remove checks, or weaken assertions to pass.
- Bugs need meaningful regression tests: reproduce first when feasible, fix,
  verify. Use deterministic fixtures and isolated data, never production data.
- Execute QA cases and inspect the approved normal/empty/loading/error states,
  layouts, keyboard/focus, copy, or corresponding CLI/service behavior. Record
  observations in `REVIEW.md`; tests/builds alone do not prove polish.
- At every stop, update handoffs with commands/results, local evidence paths,
  risks, blockers, Git state, and one precise next action. Do not call blocked,
  interrupted, or stale evidence passing.
- On interruption, run `scripts/Get-FactoryStatus.ps1 -ProjectRoot .`, inspect Git,
  worktrees, handoffs, and active workers/services before resuming. Preserve edits;
  do not auto-reset, clean, merge, delete worktrees, or kill recorded PIDs. Confirm
  process identity and service ownership for port conflicts; choose a free port
  when ownership is unclear. Reconcile state, then rerun checks after resuming.
- Factory kit updates are deliberate adaptations, never automatic overwrites.
  Keep product-specific commands and reviewed policy when adopting improvements.
