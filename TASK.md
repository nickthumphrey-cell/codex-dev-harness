# Current factory handoff

## Milestone and status

Make this repository a reusable, product-neutral local software factory starter.
Status: complete; final verification passed and ready for human review.

Acceptance criteria:

- A fresh product can be initialized separately without choosing a product stack,
  requiring a model API key, overwriting existing files, or creating a commit.
- Product templates cover specs, acceptance criteria, milestone/task ownership,
  durable handoffs, test strategy, preview quality, and human merge review.
- Parallel writers have explicit worktree/branch isolation and serial integration.
- Missing/failed checks cannot be reported as a passing executable suite.
- Regression tests cover real child execution and important failure paths.
- Independent review findings are addressed and the full gate passes afterward.

## User direction and Git state

- Different future products use this factory. AI safety hub is the first intended
  product; its specifications are not yet supplied and it is not implemented here.
- Agents may code, review, and fix on task branches. One milestone per run, up to
  60 minutes; stop on blockers. User approves merges and continuation to new runs.
- Working branch: `chore/factory-setup`. Initial inspection was empty/unversioned.
- While this run was active, commit `442b7a48ca0ee45bd3b9fda1b4548a067713cd14`
  (`Initial commit`) appeared. It was preserved; this agent did not create it.
  It contains the earlier docs and an intermediate version of the new scripts.
- Current changes extend that commit. No `main` branch exists yet. An `origin`
  remote appeared during the run and was preserved:
  `https://github.com/nickthumphrey-cell/codex-dev-harness.git`.
  This agent did not configure it or push, merge, deploy, or schedule execution.
- New files are marked intent-to-add for diff/whitespace checks; their contents
  remain unstaged. Inspect actual Git state before any later action.
- First explicit implementation time checkpoint: 2026-12-17 04:44:43 UTC.
  Subsequent work stayed inside the 60-minute run policy; no auto-continuation.

## Changes

- `AGENTS.md`, `README.md`: reusable factory instructions and entry prompt.
- `.factory/Verify.ps1`, `.factory/checks.json`, `.gitignore`: executable registry,
  fail/block results, local JSON evidence, staged/unstaged whitespace gates.
- `scripts/Initialize-Product.ps1`: separate non-overwriting product initializer.
- `templates/product/`: agent guide, README, spec, plan, handoff, testing plan,
  review record, pending check registry, and evidence/environment ignore rules.
- `docs/WORKFLOW.md`, `docs/TESTING.md`, `docs/DESIGN.md`: agent coordination,
  regression/polish criteria, current Codex capabilities and Fabro assessment.
- `tests/factory.tests.ps1`: dependency-free disposable-repository regression tests.
- No Fabro source code copied, external dependency installed, or model API used.

## Verification and review evidence

- Original baseline: Git 2.54.0.windows.1; no app/source/setup/build/lint/tests.
  Initial Git status/root commands failed as expected before Git initialization.
- PowerShell 7.6.9 is available. Sandboxed process startup failed with
  `CreateProcessWithLogonW failed: 1920`; approved execution outside it works.
- Initial regression run: 14 passed, 4 failed. Exposed multiple Git lookup results,
  relative command lookup, missing staged-whitespace gate, and a cascading ignore
  check failure because initialization had failed. All causes were fixed.
- `pwsh -NoProfile -File tests/factory.tests.ps1`: 19 passed, 0 failed after fixes.
- `pwsh -NoProfile -File .factory/Verify.ps1 -Profile full`: passed 19 regressions
  and both whitespace checks before the final test-isolation improvement.
- Independent read-only reviewer: `/root/review_verifier`. Initial findings fixed:
  executable resolution now follows working-directory selection; staged whitespace
  is checked. Second review requested a disposable copied-factory fixture for the
  nested-destination negative test. This test isolation fix is applied.
- PASS: final full gate after the last test-isolation fix: 19 regressions passed,
  0 failed; staged and unstaged whitespace checks both passed, overall exit 0.
  Evidence: `.factory/evidence/20261217T050426823-249f6056cf7646a68a46ca053c8f3378.json`.
- Reviewer confirmed the copied-fixture fix; no unresolved blocking code findings.
- Final implementation verification checkpoint: 2026-12-17 05:04:27 UTC.
- Git LF-to-CRLF warnings reflect existing `core.autocrlf=true`; settings unchanged.
- Product setup/run/build/lint/test commands remain PENDING in generated products.
  Factory success does not verify any application or guarantee product quality.

## Limitations and next action

The scripts run registered checks; Codex follows the documented coding/review loop.
There is no automatic backlog worker, process watchdog, scheduler, or hosted
execution. No parallel product worktrees were created or tested in this milestone;
parallel operation is documented, and a real separate reviewer was used here.
A real product scaffold must establish and verify its own stack-specific commands.

Exact next task: use the user's supplied AI safety hub specification to initialize
its separate product repository, prepare SPEC.md / PLAN.md / TESTING.md, identify
material decisions, and propose one measurable first implementation milestone.
Get direction approval before scaffolding the product. Review the factory changes
and establish the desired base branch before relying on them for parallel work.
