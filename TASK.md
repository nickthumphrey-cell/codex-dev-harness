# Kit provenance and status milestone

Started 2026-12-18 21:43 UTC; deadline 22:43 UTC (60-minute budget).
User authorized provenance, concise/live status, setup branch rename to master,
and remote synchronization. CI explanation only; no workflow or merge authorized.
About 45 minutes remain at handoff preparation; checks and sync are reserved.
Base fdbff0e on feat/recoverable-verification; clean at start. Implementation is
on codex/kit-provenance-status. Coordinator owns writes; QA/review are read-only.

## Acceptance and result

- AC1: .factory/source.json records factory HEAD and dirty state; exported kits
  explicitly lack revision/dirty identity, including inside unrelated repos.
- AC2: JSON default and gate exit preserved; -Format Summary and -CheckRemote
  provide concise/cached/live status. Queries have a deadline, never fetch, and
  report missing/unreachable/unknown states explicitly. Tests exercise read-only
  files/evidence/refs/config/index and real local-remote graph states.
- AC3: local chore/factory-setup renamed master (93a617f). Push feature history,
  preserving master as the original base. Remote default-branch rename remains
  blocked on GitHub sign-in; SSH Git access alone cannot change the default name.

## Verification and review

- pwsh -NoProfile -File tests/factory.tests.ps1: 21 passed, exit 0.
- pwsh -NoProfile -File tests/reliability.tests.ps1: expanded 18-case suite passed,
  exit 0. The final gate repeats it with the last URL-classification assertions.
- git diff --check: exit 0.
- Independent QA /root/kit_status_qa derived cases before implementation and then
  executed read-only interface/argument probes; no blocking findings.
- Fresh reviewer /root/kit_status_review found deadline/custom-SSH/URL handling
  issues, now fixed with regression coverage; final re-review has no blockers.
- Initial sandboxed temporary-Git tests failed on access restrictions. Scoped
  execution passed; failures were not masked or treated as product regressions.
- Git ref rename was initially rejected by automatic review due to a syntax
  misunderstanding. Read-only git branch -h confirmed old/new name arguments;
  explicit --move retry succeeded without touching the current task branch.

Details and limitations: reports/kit-provenance-status.md. No services started.
Original worker worktrees remain unchanged. No factory policy/exclusions changed.
The expanded reliability suite has a 600-second registry budget (formerly 300);
individual query timeout checks and coverage requirements are unchanged.

## Final gate and next action

This handoff is committed before the final gate. The current result is authoritative:

pwsh -NoProfile -File .factory/Verify.ps1 -Profile full
pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -Format Summary -CheckRemote

Keep later run output in ignored .factory/evidence/; do not edit source to add the
final report name. Push codex/kit-provenance-status and feat/recoverable-verification
using explicit refs, then compare live tips. Complete the authenticated GitHub
rename from chore/factory-setup to master and update local master's upstream.
No merge, CI enablement, deployment, or automatic continuation is authorized.
