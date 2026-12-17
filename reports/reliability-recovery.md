# Reliability and recovery milestone

Scope: implement the improvements identified after the reading-list pilot while
keeping the factory local, product-neutral, and dependency-free. Run started
2026-12-17 15:00:25 UTC; stop deadline 16:00 UTC. Branch:
`feat/recoverable-verification`. No push, deployment, or merge to main is included.

## Implemented

- Split the verifier into orchestration (`Verify.ps1`), shared identity/policy/JSON
  helpers (`Engine.psm1`), and one isolated command worker (`Run-Check.ps1`).
- Write a RUNNING report before checks, checkpoint each completed check, and stream
  stdout/stderr to separate files. JSON replacement is atomic. Reports/console
  retain only bounded 16 KiB tails per stream; full logs stay on disk.
- Default command timeout is 120 seconds, configurable from 1 through 3600 per
  command. A worker startup/cleanup grace period is separate. Timeouts and incomplete
  results never pass; later checks can still run.
- Windows Job Objects contain command descendants. A startup barrier prevents
  command execution before assignment. Owner PID plus start time guards against
  PID reuse. Parent death, worker termination, and completion close containment;
  inherited-pipe descendants are stopped so successful commands can finish cleanly.
- Reports identify commit, branch, dirty files, staged changes, Git-visible content,
  check/policy/runner hashes, and basic tool versions. Start/end differences block.
- `.factory/requirements.json` preserves required IDs/profiles, acceptance mappings,
  and exact exclusion reasons. Missing/null policies, missing required checks,
  narrowed required profiles, malformed mappings, and unapproved exclusions block.
- `scripts/Get-FactoryStatus.ps1` reads actual Git state, worktrees, handoffs, and
  reports. It returns success only for a current PASS; stale evidence, dead owners,
  malformed reports, unresolved conflicts, and incomplete checks cannot imply success.
- A checkout lock prevents duplicate verification. Git conflicts block the gate.
- Generated products include all engine files, the policy, and recovery helper.
  Existing products are not overwritten automatically.
- Templates now make observable acceptance and polish explicit and provide `QA.md`.
  Independent QA derives cases from the approved spec before reading implementation.
  Routine fixes reuse approved cases rather than repeating planning ceremonies.
- CI workflow example and branch-protection guidance are opt-in documentation in
  `docs/CI.md`. No remote service or rules were configured.

## Validation

The original suite passed all 19 tests against the refactored engine. A separately
authored reliability suite passed its 15 real-process scenarios before final
test-safety improvements; the final full gate reruns both against the final commit.
Read the current identity-bound result rather than treating this prose as a gate:

```powershell
pwsh -NoProfile -File .factory/Verify.ps1 -Profile full
pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -ProjectRoot .
```

The reliability suite covers real sleeping commands, timeout overrides, live
logs/checkpoints, forced verifier termination and descendant cleanup, fresh-process
read-only recovery, stale tracked/untracked source, duplicate verification,
missing/malformed required policies, exact native arguments, explicit batch
rejection, successful-check descendant cleanup, exclusion reasons, input mutation,
and a real Git merge conflict. Fixtures are disposable; failed fixtures are retained
for diagnosis. Cleanup checks paths and process identities.

## Fresh-context agent recovery rehearsal

In addition to process tests, the coordinator prepared a separate fixture with
worker A committed, worker B partially edited in its own attached worktree, and
unrelated dirty `TASK.md` and `user-notes.txt` files. A new agent received only the
worktree path and recovery assignment, with no parent conversation history.

The agent read the handoff and recovery status (BLOCKED_OR_FAILED with no prior
report), reproduced B's failing targeted check, completed only its owned file and
handoff, and committed `8b73b2f`. It confirmed SHA256 equality for 12 unrelated files.
The coordinator independently checked the two unrelated dirty files against saved
hashes, integrated B with A, and passed the combined full fixture gate. The unrelated
edits remained dirty and unchanged. Evidence:
`.factory/evidence/recovery-rehearsal.json` and `recovery-full-report.json`.

This demonstrates fresh-agent recovery from an intentionally interrupted handoff;
it is not a claim that the desktop app was actually crashed/restarted. Recovery
worktree: `C:/Users/nickt/.codex/worktrees/factory-recovery-session/fixture`.
The controlled fixture and worktree remain available for inspection.

## Independent review and fixes

The fresh read-only reviewer identified and verified fixes for a null-policy
coverage bypass, Windows batch argument corruption, descendant lifetime problems,
timeout zero validation, and excessive inline-output memory. It independently
probed empty/quoted native arguments, timeout descendant cleanup, and successful
inherited-pipe cleanup. Test-harness cleanup now verifies start times, and the
concurrent-run test uses a release handshake instead of a timing assumption.

Original default-sandbox tests encountered temporary Git/AppData access failures.
Scoped elevated execution allowed the process/Git fixtures to run. This is an
environment limitation, not evidence that required product checks may be skipped.

## Boundaries

Execution is currently Windows-only. Direct `.cmd`/`.bat` commands block; use
native executables such as node/git/pwsh with explicit arguments. Symlink targets,
ignored files, installed dependencies, and environment contents are not content
snapshots; submodules need separate verified checkouts. Start/end fingerprints do
not detect transient edits restored between captures. Policy files cannot prove
human approval or prevent an authorized author changing both policy and tests.

This remains a bounded Codex workflow, not an unattended task scheduler, an
immutable sandbox, or a hard watchdog for the whole agent session. Remote CI and
merge rules still need explicit adoption. Existing generated product kits require
a reviewed migration. No unrelated product repository was updated in this task.

Next: review the local feature branch and current gate status; then adopt the new
kit for the next product milestone and refine the hub specification. Do not begin
another build or configure remote services automatically.
