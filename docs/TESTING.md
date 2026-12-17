# Verification and regression policy

## Where tests run

Factory scripts/tests live here and run locally on Windows with PowerShell 7 and
Git. Every generated product gets its own verifier, registry, and testing plan.
Run product tests from that product's worktree. Use its native framework conventions
for source and tests. No universal framework choice is imposed on different builds.

The factory's regression suite is dependency-free:

```powershell
pwsh -NoProfile -File tests/factory.tests.ps1
pwsh -NoProfile -File .factory/Verify.ps1 -Profile full
```

The tests create disposable product repos in the OS temporary directory, exercise
the initializer and real child-process checks, and remove only their own verified
temporary path. They do not modify the user's products, commit, or use a model API.
Git whitespace checks exclude untracked files: mark intended new files with
`git add --intent-to-add -- <files>` before reviewing/checking the full diff.

## Runner contract

`.factory/checks.json` is trusted executable configuration. Review changes to it
like code. It is not a sandbox and should never contain credentials. Each entry
has a unique `id`, `profiles` containing `full` (and optionally `quick`), and a
`status`: `ready`, `pending`, or `not-applicable`.

Example entry after choosing a stack; this is illustrative, not a verified
product command:

```json
{
  "id": "unit",
  "profiles": ["quick", "full"],
  "status": "ready",
  "command": "pwsh",
  "args": ["-NoProfile", "-File", "scripts/Test-Unit.ps1"],
  "workingDirectory": "."
}
```

The executable and arguments are separate; shell strings are not evaluated by
the runner. Use an executable such as `pwsh`, `python`, or your package manager.
If a wrapper script calls native tools, it must propagate their nonzero exit
codes. A wrapper that swallows failures can defeat any outer gate.

Checks run serially. A nonzero exit is FAIL; a missing command/directory or pending
check is BLOCKED. Malformed configuration blocks the suite. A not-applicable entry
requires a reason, and an entirely nonexecuting suite cannot pass. All selected
checks are attempted so one report can describe multiple issues. Process output,
exit codes, timing, and status go to `.factory/evidence/<run-id>.json`; the overall
process exits 1 for failure/blockage and 0 for a passing executable suite.

The runner has no process timeout or agent-spawning logic. Use framework timeouts
for tests and interrupt a hung process; the 60-minute budget is a workflow policy.
It checks configured entries, not whether someone removed a required category;
the reviewer must compare the registry and evidence against the spec/test plan.

## Product quality gates

At scaffolding, implement exact clean-setup, preview, lint/typecheck, unit,
integration, end-to-end, and build commands as relevant. Record versions and
locations in the product `AGENTS.md`, README, and `TESTING.md`. Pending entries
must become executed checks or justified exclusions; do not use placeholder
commands that merely print success.

During coding, run fast and affected tests. For bug fixes, add a meaningful test
that fails with the defect and passes with the fix when feasible. Include negative
cases, permissions, failure states, and boundaries according to the feature's risk.
Use isolated deterministic fixtures rather than live customer data or unreliable
external services. Record pre-existing failures separately.

Before milestone approval, run full regression on the integrated code after the
last fix. Link acceptance IDs to evidence. Do not hide flakiness with reruns,
remove assertions to pass, or treat coverage percentage as a substitute for
behavior. Fresh review should challenge both the code and the tests.

Polish needs observed user experience: inspect the main journey and error/empty/
loading states, layouts, keyboard/focus, readable text, and setup instructions.
For non-UI products, inspect examples, help, error reporting, and operational
behavior. Capture findings/screenshots or CLI examples in `REVIEW.md`.

Once a remote and CI provider are chosen, run the same full command on clean CI
checkouts. Add branch protection and required checks then. None is configured by
this local-only starter, and a local script cannot enforce a human merge gate.
