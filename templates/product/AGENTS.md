# Product working agreement

- Read `SPEC.md`, `PLAN.md`, `TASK.md`, and `TESTING.md` before editing. These
  describe the product; do not inherit assumptions from another product repository.
- Source/test locations, stack, setup, and run commands are pending. Record exact
  verified locations and commands here when scaffolding is complete.
- PowerShell 7 verifier: `pwsh -NoProfile -File .factory/Verify.ps1 -Profile full`.
  Use `quick` during development. The initial pending checks intentionally block.
- Get approval of product direction before implementation. Once approved, choose
  routine implementation details autonomously; ask only for material decisions.
- One approved milestone per run, up to 60 minutes. Use `/goal` for long tasks
  when available. Record start time, remaining budget, and evidence in `TASK.md`.
  This budget is policy, not a process watchdog. Stop at blockers/time.
- Inspect Git status, preserve user edits, and use a task branch or worktree.
  Local commits may checkpoint your intended changes. No merge into `main`, push,
  deployment, spending, or external messages without user authorization.
- Delegate independent tasks to subagents when available. Each parallel writer
  needs its own worktree/branch, explicit owned files, dependencies, and acceptance
  tests. Never switch branches in a checkout used by another agent. Shared-checkout
  subagents should be read-only. Use serial work if safe isolation is unavailable.
- The coordinator owns `PLAN.md` and integration. Workers use separate handoff
  files under `.factory/tasks/<task-id>.md`. Integrate serially into the milestone
  branch and test the combined result before presenting it for human merge review.
- Loop: implement, run quick/relevant checks, request a fresh read-only review,
  fix actionable findings, and rerun affected checks. Run full regression checks
  after integration and after the last fix. Stop when acceptance criteria pass and
  no blocking review finding remains. Backlog unrelated improvements.
- Treat unknown/missing checks as blocked. Register exact executable/argument
  arrays in `.factory/checks.json`; never mask failures, silently remove checks,
  or weaken assertions. Mark not-applicable only with a real reason.
- Bug fixes need meaningful regression tests: reproduce first when feasible, fix,
  then verify. Use deterministic fixtures and isolated data; no production data.
- UI products require a preview and inspection of normal, empty, loading, error,
  narrow-screen, keyboard, and focus states as relevant. Record evidence in
  `REVIEW.md`; automated tests alone do not prove polish.
- Before ending, the coordinator updates `TASK.md` and `REVIEW.md` with results,
  evidence paths, risks, changed files, and one precise next action. Resume from
  recorded Git state and check for new user edits. Workers update only their own
  handoff file, not the coordinator's root records. Do not restart blindly.
