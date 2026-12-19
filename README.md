# Local software factory

A reusable starter for turning different specifications into tested, reviewable
software with Codex, Git, and PowerShell 7. Use Codex through your ChatGPT account;
this starter makes no model API calls. The AI safety hub is the first intended
product, not a constraint on the factory.

## What is autonomous

Codex coordinates one approved milestone at a time: plan, implement, run checks,
review, fix, and repeat for up to 60 minutes. You guide material product choices,
review the initial direction and a usable preview, and approve merges. New runs
need user direction; the starter does not automatically consume a whole backlog.

This is an executable project starter and a documented agent workflow. It is not
a scheduler or deterministic agent supervisor. Scripts enforce check results;
instructions govern agent behavior. They cannot guarantee quality, independently
launch agents, enforce a wall-clock deadline, or continue local work during sleep.

Parallel agents are possible in Codex. Give independent writers separate
worktrees and branches, then integrate serially on a milestone branch and test
the combined result. Subagents may share files unless explicitly isolated.
See [the workflow](docs/WORKFLOW.md) for coordination and human gates.

## Start a product

1. Review this setup and ensure an approved committed base branch exists before
   creating worktrees. `TASK.md` records the current setup branch and Git state.
2. Ask Codex to create a separate product repository using this starter. Example
   PowerShell command, run from the factory (destination must not exist):

   ```powershell
   pwsh -NoProfile -File scripts/Initialize-Product.ps1 -Destination ..\ai-safety-hub
   ```

3. Open the new product folder as a Codex project. Supply your specification in
   `SPEC.md`, including what a useful, sufficiently polished result means. Use
   the prompt below. Codex batches essential questions, proposes the stack and
   milestones, and waits for direction approval before implementation.
4. The first scaffold establishes real setup/run/check commands and tests. Until
   then, the generated verifier deliberately reports BLOCKED, not success.
5. Review the first usable preview, then guide the next milestone. Keep products
   in separate repositories. Existing repos should adopt files selectively.

```text
Read AGENTS.md and the supplied specification. Prepare SPEC.md, PLAN.md, and
TESTING.md. Batch the material questions and recommend sensible technical defaults.
Propose one first milestone with concrete acceptance and polish criteria. Before
implementation, have independent QA derive cases from the approved spec without
reading implementation; record these in QA.md and execute them afterward.
Wait for my approval of the direction before implementing. Then use parallel
agents where work is independent, with a separate worktree per writer. Code,
check, review, and fix within a 60-minute run; stop on blockers. Provide a usable
preview and evidence. I approve merges and any continuation beyond this run.
```

For a later approved milestone, use `/goal` with the milestone, constraints, and
completion criteria when supported. Goal/persistent features and account limits
still apply; checkpoint files support another session.

## Verify the factory

Run on Windows from this directory with Git and PowerShell 7 available:

```powershell
pwsh -NoProfile -File .factory/Verify.ps1 -Profile full
```

The suite exercises initialization and verification, then checks Git whitespace.
New files must be included in Git's diff with `git add --intent-to-add -- <files>`.
Reports are written incrementally to ignored `.factory/evidence/`. Commands have
a default 120-second timeout each; the run budget remains workflow policy.
Use native executables (node, git, pwsh -File); direct .cmd/.bat commands block.
Commit final handoff/source changes before the final gate. Later edits or commits
make its evidence stale; inspect it with the read-only status command.
Inspect current evidence and recovery hints with:

```powershell
pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -ProjectRoot .
```

For a concise view, add `-Format Summary`. Add `-CheckRemote` to query the
configured upstream live (15-second deadline; override with
`-RemoteTimeoutSeconds 1..120`). Without it, remote comparisons use cached
tracking refs and are labeled `cached`. No upstream, missing branches, failed
queries, and unavailable ancestry are explicit; the helper never fetches or
changes refs. Its exit code still describes the verification gate, not sync.

A current PASS applies to the configured checks and Git-visible state. Ignored
files, dependencies, and environment contents are not content-hashed. See [testing](docs/TESTING.md)
for regression policy, evidence rules, and the command registry format.

## Files

| Location | Purpose |
| --- | --- |
| `AGENTS.md` | Short durable instructions for factory maintenance |
| `TASK.md` | Current milestone, results, and resume action |
| `docs/WORKFLOW.md` | Planning, parallel integration, and review gates |
| `docs/TESTING.md` | Test layers, required-check policy, evidence, and runner contract |
| `docs/CI.md` | Hosted factory gate, evidence, and merge controls |
| `docs/DESIGN.md` | Codex capabilities, Fabro influence, and current limits |
| `templates/product/` | Product spec, plan, independent QA, handoff, review, agent guide |
| `scripts/Initialize-Product.ps1` | Non-overwriting initializer; creates Git, no commit |
| `.factory/` | Verifier, executable registry, required-check policy, local evidence |
| `scripts/Get-FactoryStatus.ps1` | Read-only current evidence, Git, and recovery status |
| `tests/` | Factory regression tests; no external test packages |

No application, scheduler, or external service is provisioned. Product build
and UI tests belong in each product repo.

Copied product kits are independent snapshots. Adopt factory updates deliberately:
review the diff, adapt product commands/policy, and rerun the gate. There is no
automatic overwrite or update service. This factory has an authorized
[hosted full-gate workflow](docs/CI.md). Generated products still adopt CI and
remote required checks explicitly; the initializer changes no remote settings.

New kits include `.factory/source.json` with a schema version, factory source
commit, and dirty flag. A dirty source means the commit alone cannot reproduce
the kit. Exports without their own Git checkout record unavailable/null source
identity, including exports inside an unrelated repository. Keep this file in
the product's history as its initial provenance; compare the recorded factory
revision with a proposed upgrade and review/adapt changes before updating it.
