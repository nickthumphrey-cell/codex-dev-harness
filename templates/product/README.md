# Product starter

Product name, purpose, source locations, and stack: pending specification review.

Start by supplying `SPEC.md`. Codex should propose a direction and first milestone
in `PLAN.md` for your approval. It can then implement, test, review, and fix on a
task branch within a 60-minute run. You approve merges and further runs.

## Commands

| Purpose | Command | Verified result |
| --- | --- | --- |
| Prerequisites and versions | Pending stack choice | Not run |
| Setup from a clean checkout | Pending scaffold | Not run |
| Run a local preview | Pending scaffold | Not run |
| Quick checks | `pwsh -NoProfile -File .factory/Verify.ps1 -Profile quick` | Initially BLOCKED |
| Evidence/recovery status | `pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -ProjectRoot .` | No current PASS |
| Full regression gate | `pwsh -NoProfile -File .factory/Verify.ps1 -Profile full` | Initially BLOCKED |

Before implementation, independent QA derives cases from the approved spec in
`QA.md` without reading implementation, then executes them against the result.

`.factory/checks.json` is the command registry; `.factory/requirements.json`
preserves required IDs/profiles, acceptance mappings, and reviewed exclusions.
Replace pending entries with
verified executable/argument arrays when the stack is established. Read
`TESTING.md` for each test layer. Each command has a default 120-second limit;
interrupted or stale evidence is
not passing. Check reports are incremental local JSON files in ignored
`.factory/evidence/`; summarize the evidence in `TASK.md` and `REVIEW.md`.

No source, dependencies, tests, scheduler, CI, or deployment has been installed.
Create the initial reviewed commit before making additional worktrees. Use one
worktree per parallel writer and unique test ports/databases for each checkout.
Do not treat a second branch name in the same folder as an isolated workspace.

This starter was copied from the local software factory. Updates are explicit;
it does not automatically pull new factory instructions into an existing product.
`.factory/source.json` records the factory source commit and dirty flag at
generation, or unavailable/null values for exports without their own Git revision.
Keep it as provenance; review and adapt factory differences before an upgrade.
A dirty source commit alone does not reproduce the copied kit.

For concise status, use `pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1
-Format Summary` (on one line). Add `-CheckRemote` for a bounded live upstream
query; otherwise comparisons are explicitly cached. The helper never fetches or
changes refs. Unknown/missing/unreachable remote states do not imply sync. Its
exit code describes the local gate only; JSON remains the default for automation.
