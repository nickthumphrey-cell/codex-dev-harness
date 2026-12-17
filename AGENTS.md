# Repository guide

## Purpose and map

- This is a reusable software factory starter, not the AI safety hub itself.
  Keep product implementations in separate repositories.
- Read `README.md`, `docs/WORKFLOW.md`, `docs/TESTING.md`, and `TASK.md`.
- `.factory/Verify.ps1` runs registered checks; `.factory/checks.json` defines them.
- `scripts/Initialize-Product.ps1` creates a product repo from `templates/product/`.
- `tests/factory.tests.ps1` exercises initialization and verification failure paths.
- No product framework, deployment, or AI API key is required here.

## Verified commands (PowerShell 7)

- `pwsh -NoProfile -File .factory/Verify.ps1 -Profile full`
- `pwsh -NoProfile -File tests/factory.tests.ps1`
- `pwsh -NoProfile -File tests/reliability.tests.ps1`
- `pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -ProjectRoot .` (exit 0 only for a current PASS).
- `git status --short --branch` and `git diff --check`.
- Before whitespace checks, include new intended files with
  `git add --intent-to-add -- <files>`; contents stay unstaged.
- These verify the factory, not application behavior. Generated product checks
  start pending and must not be called passing until configured and executed.

## Working agreement

- One milestone per run, measurable acceptance criteria, up to 60 minutes; use
  `/goal` for longer tasks when available. A run budget is policy, not a watchdog.
- Read Git status first. Preserve existing user changes. Work on a task branch
  or isolated worktree. No merge into `main`, push, publish, or deploy without
  user authorization. Local task commits may checkpoint only your intended files.
- Follow the implement -> check -> review -> fix loop in `docs/WORKFLOW.md`.
  Stop on blockers, required product decisions, exhausted time, or completion.
- Delegate independent work to subagents when available. Give each a bounded
  contract and explicit file ownership. Parallel writers require separate
  worktrees; subagent creation alone does not provide isolation. Read-only review
  can share a checkout. Fall back to serial work when isolation is unavailable.
- Request a fresh read-only reviewer for meaningful code changes when available.
  Review the complete milestone diff and test gaps; rerun checks after fixes.
- Never mask failed commands, silently skip required checks, weaken tests to get
  green, or treat review prose as test evidence. Add meaningful regression tests
  for bugs; reproduce failure before fixing when feasible.
- Record state, budget, exact commands/results, blockers, and the next action in
  `TASK.md`. Keep evidence local in ignored `.factory/evidence/`.
- Update templates when shared conventions change. Keep product assumptions out
  of the factory and preserve existing user work.

## Evidence and recovery

- .factory/requirements.json preserves required checks, profiles, acceptance
  mappings, and exact exclusion reasons; policy changes need human review.
- Windows workers bound check execution, stream separate logs, and contain
  descendants in Job Objects. Direct batch commands block; use native executables.
- Before final verification, finish handoffs/review and commit intended changes.
  Later code, staging, or commit changes invalidate prior evidence. Keep additional
  run notes in ignored evidence and inspect current status read-only.
- Recover from interrupted work by inspecting Git, worker handoffs, evidence,
  and service ownership. Never auto-reset edits or kill an unverified stale PID.
- At meaningful milestone planning, have independent QA derive cases from the
  approved spec before reading implementation, then execute them and fresh-review
  results. Reuse approved cases for routine fixes; avoid duplicate planning rituals.
