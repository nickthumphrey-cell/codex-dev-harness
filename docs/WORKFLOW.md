# From specification to reviewed product

## Direction and milestones

The coordinator reads the supplied spec, inspects the target repo and baseline,
and turns it into `SPEC.md`, `PLAN.md`, and `TESTING.md`. Batch questions that
affect users, data, scope, cost, platform, or architecture. Recommend defaults
instead of requiring the user to design every technical detail. Human approval
of this direction authorizes routine decisions inside it.

Use milestones that produce demonstrable vertical slices. The first establishes
clean-checkout setup, real test commands, a behavior test, a build, and a preview.
Later milestones extend the product. Include an explicit polish milestone with
user journeys and quality criteria; do not rely on an open-ended instruction to
"make it better." Some products need data permissions, moderation, migrations,
or operational documentation as explicit acceptance criteria.

## Run state and loop

```mermaid
flowchart TD
    S[Specification and baseline] --> P[Proposed scope and milestones]
    P --> H{Human approves direction}
    H -->|Revise| P
    H -->|Approve| I[Implement bounded task]
    I --> C[Run relevant checks]
    C -->|Fail| F[Fix in scope]
    F --> C
    C -->|Pass| R[Fresh read-only review]
    R -->|Blocking finding| F
    R -->|Clear| A[Integrate task results serially]
    A --> G[Full regression and acceptance review]
    G -->|Fail| F
    G -->|Pass| V[Usable preview and human merge review]
```

Every active stage also exits to a checkpoint on blockers or the 60-minute run
limit. Record start/deadline in `TASK.md`; allow time for final checks and handoff.
The scripts do not enforce a wall-clock timeout, and check commands should use
their own framework timeouts. An exhausted budget does not authorize another run.

After each meaningful change, run relevant quick checks and review behavior/test
coverage. Fix actionable issues within the same milestone. Stop if there is no
progress on repeated failures; explain the diagnosis and the decision needed.
Unrelated enhancements go to the backlog. A green gate plus resolved blocking
findings and met acceptance criteria ends the coding loop.

## Parallel agents and worktrees

Use one coordinator, initially up to two builders, and a fresh reviewer after
the builders finish. Stay within the tools and account limits actually available.
Read-only research/review can run in parallel in the shared checkout. Each writer
needs a separate worktree and branch: creating a subagent does not create either.

Before delegating, define: task ID, dependency commits, owned files/interfaces,
acceptance IDs, exact test commands, worktree path/branch, deadline, and expected
handoff. If isolation cannot be created, serialize writers. Do not let workers
switch branches in the coordinator's checkout. Prefer workers without overlapping
lockfiles, generated outputs, shared schema, or config; assign those centrally.

Worktrees require a committed base. After the initial reviewed commit, create a
milestone branch. Example in a product repository, with a committed
`milestone/m1` base already created:

```powershell
git worktree add -b task/m1-ui C:\Users\nickt\.codex\worktrees\m1-ui\ai-safety-hub milestone/m1
git worktree add -b task/m1-api C:\Users\nickt\.codex\worktrees\m1-api\ai-safety-hub milestone/m1
```

Replace names for each project. These are examples, not commands already run.
When Codex creates a Git worktree, attach/link that checkout to the task using
the app's worktree attachment capability. Open a separate coding chat on each
worktree if delegation tools cannot target separate checkouts reliably.

Each worktree needs its own dependency setup, environment variables, test database,
ports, and build outputs. Git shares history, not installed dependencies or service
isolation. Never use one database or port concurrently without an isolation plan.

Workers only edit their owned files and `.factory/tasks/<task-id>.md`; they do not
edit coordinator-owned `PLAN.md`, root `TASK.md`, or `REVIEW.md`. The handoff records
base/result commits, files, commands and exit codes, findings, and unresolved risks.
Local task commits may include only intended files, with no secrets or evidence
logs. A reviewer must label self-review honestly if a fresh agent is unavailable.

## Integration is its own task

The coordinator checks a clean integration worktree and the expected base, then
integrates worker commits one at a time into the milestone branch. Resolve
conflicts with awareness of both task contracts. Run affected tests after each
integration and the full suite on the combined branch. Individually passing
branches do not prove compatibility. Re-review the final diff, including conflict
resolutions, and rerun the full gate after the last fix.

Merging worker results into the task integration branch is within the coding
workflow. The user approves the final merge into `main`. Do not automatically
delete worktrees/branches or clean untracked files; retain them until review and
preserve user edits.

## Human touchpoints and handoff

Human guidance is expected at initial scope/stack approval, material ambiguous
requirements, the first usable preview, and final merge. Routine technical choices
inside the approved direction do not require repeated permission. Deployment,
paid services, and external messages require their own authorization.

At the end, update `TASK.md` with Git state, commands/results, evidence paths,
remaining time, blockers, decisions, and one next task. Record findings and quality
evidence in `REVIEW.md`. Resume by rereading these files and inspecting actual Git
state; progress prose can be stale. Never call a milestone complete when required
checks are blocked. The files support resumption; they do not restart Codex.
