# From specification to reviewed product

## Direction and bounded milestones

Read the spec, repository guide, actual Git state, and baseline first. Prepare
`SPEC.md`, `PLAN.md`, and `TESTING.md`; batch questions affecting users, data,
scope, cost, platform, or architecture and recommend defaults. Human approval
of the direction authorizes routine decisions inside it.

Give every acceptance criterion an ID, concrete trigger/input, observable result,
and automated check or manual evidence. Define polish as inspectable states and
thresholds, not "make it better." Include an explicit polish milestone where
needed. The first vertical slice proves clean setup, a behavior test, build, and
usable preview. Product-specific permissions, data, migrations, and operations
belong in that product's spec.

Before implementation, assign an independent QA agent the
approved spec and supported platform constraints. QA writes cases in `QA.md`
from expected behavior, including negative/boundary cases and polish. Keep that
initial derivation independent of implementation; afterward QA can inspect code,
run cases, and challenge coverage. If unavailable, label coordinator-derived
cases honestly. Do not invent approval or treat a QA plan as executed evidence.

## Implement, check, review, fix

One milestone per run, up to 60 minutes; use `/goal` when available for longer
work. Record start/deadline in `TASK.md` and reserve time for checks and handoff.
The budget is policy, not a whole-agent watchdog. Per-command verification
limits bound checks, not the session. An exhausted budget authorizes no new run.

1. Implement a bounded task within the approved acceptance criteria.
2. Run relevant quick checks and independently derived acceptance cases.
3. Fix actionable failures in scope, preserving failing regression evidence.
4. Request a fresh read-only review of the complete milestone diff and test gaps.
5. Integrate serially; run the full gate after the final fix on the combined state.
6. Present a usable preview, acceptance evidence, limitations, and merge review.

Repeat until acceptance passes and blocking findings are resolved. Stop for
blockers, material product decisions, repeated failures without progress, time,
or completion. Backlog unrelated improvements. Review prose never substitutes
for executing required checks; blocked checks prevent a completion claim.

## Parallel agents and ownership

Use one coordinator, up to two initial builders, and a fresh reviewer, within
available tools/account limits. Each parallel writer needs a separate worktree
and branch. Read-only research/review can share a checkout. Serialize when safe
isolation is unavailable; subagent creation alone does not isolate files.

Before delegating, specify task ID, dependency/base commits, owned files and
interfaces, acceptance IDs, exact checks, worktree/branch, deadline, and expected
handoff. Assign shared schemas, lockfiles, generated outputs, and config centrally.
Never switch branches in another worker's checkout.

Worktrees require a committed base. For example, in a product with an existing
`codex/m1` milestone branch:

```powershell
git worktree add -b codex/m1-ui C:\Users\nickt\.codex\worktrees\m1-ui\product codex/m1
git worktree add -b codex/m1-api C:\Users\nickt\.codex\worktrees\m1-api\product codex/m1
```

Replace names for the project. Attach/link created worktrees to the task using
the desktop app when supported. If delegation cannot reliably target isolated
checkouts, use separate coding chats or serialize. Each worktree also needs its
own dependencies, environment, ports, data, and build outputs; Git shares history,
not services. Never share a database or port concurrently without a plan.

Workers edit only owned files and `.factory/tasks/<task-id>.md`; the coordinator
owns `PLAN.md`, root `TASK.md`, integration, and final `REVIEW.md`. Handoffs record
owner/worker, worktree/branch, base/result commits, files, exact commands and exit
codes, service PIDs/ports, findings, and next action. Commits include only intended
files, never secrets or evidence logs. Label self-review when fresh review is
unavailable.

## Integration and human touchpoints

Inspect the integration checkout and expected base; preserve existing user edits.
Integrate worker commits one at a time into the milestone branch, resolve conflicts
against both contracts, run affected tests, then full checks on the combined
branch. Individually passing branches do not prove compatibility. Re-review the
complete diff, including resolutions, and rerun after fixes.

Human guidance is expected for direction, material ambiguity, the first usable
preview, policy/exclusion changes, and final merge. Routine decisions inside the
approved direction need no repeated permission. No merge into `main`, push,
deployment, spending, or external messages without authorization. CI and required
checks are a separate opt-in: see [CI guidance](CI.md).

At every stop, record Git state, exact commands/results and evidence paths,
remaining budget, blockers, decisions, and one next task in `TASK.md`. Record QA,
review findings, and observed polish in `REVIEW.md`. Keep evidence local under
ignored `.factory/evidence/`. Checkpoint files support another session; they do
not restart Codex. Copied product kits receive updates deliberately: compare the
factory changes, adapt them to the product, and rerun checks. No automatic sync
may overwrite product-specific commands or policy.

## Recover an interrupted run

1. Read `AGENTS.md`, `TASK.md`, worker handoffs, and the latest evidence, then run
   `git status --short --branch`, `git worktree list --porcelain`, and
   `pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -ProjectRoot .`.
   Trust live state over old progress prose. The status command is read-only;
   interrupted/stale evidence is not success.
2. Inventory edits, staged/untracked files, branch tips, and worker ownership in
   every involved checkout. Preserve user and unfinished worker changes. Identify
   whether workers are still active before reassigning files. Do not reset,
   overwrite, auto-stash, clean, delete worktrees, or cherry-pick blindly.
3. Inspect process identity and command line before acting on a recorded PID;
   PIDs can be reused. For a port conflict, identify the listener and owning
   service/worktree. Prefer an unused local port or stop only a confirmed service
   owned by this task when authorized. Do not kill an unknown listener or stale
   PID. Update preview URLs and tests when ports change.
4. Reconcile surviving commits and edits against task contracts on the intended
   branch. Ask only for material ownership/product decisions that cannot be
   resolved safely. Do not auto-resume commands, merge branches, or infer approval
   from incomplete evidence.
5. Record the diagnosis and next bounded action. With direction to resume, rerun
   affected checks and the full gate on the final integrated state; retain earlier
   failed/interrupted reports. Dependency/environment changes may require a fresh
   setup even when the Git-visible fingerprint is unchanged.

Prepare handoff/review text and commit the intended changes before the final
verification run. Any subsequent edit, staging change, or commit changes identity
and makes prior PASS evidence stale, including edits to TASK.md. After final
verification, use the read-only status command and keep additional run notes in
ignored evidence. Do not edit source just to insert that report's filename.
Windows is the supported worker OS. Commands use native executables, with up to
20 seconds of worker startup/cleanup grace beyond the command deadline; direct
.cmd/.bat commands block. Symlink targets, ignored files, dependencies, and transient
edits restored before final capture are outside the content snapshot. Git submodules
require separate verified checkouts; unresolved integration conflicts block.
