# Current factory handoff

## Milestone

Reliability and recovery implementation on feat/recoverable-verification.
Started2026-12-17 15:00:25 UTC; deadline16:00 UTC, one bounded local milestone.
Implementation, independent review, and fresh-context recovery rehearsal complete.
This handoff is prepared before the final gate to avoid invalidating its identity.
Final pass/fail is authoritative in the current report, not a manually edited flag:

pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -ProjectRoot .

If no currentPASS is present, inspect its reason/logs and rerun the full gate.
No user code or reading-list application was overwritten. No push, deployment,
merge to main, scheduler, or remote branch rules were configured.

## Changes and commands

- Engine: .factory/Verify.ps1, Engine.psm1, Run-Check.ps1.
- Required policy: .factory/requirements.json; commands: .factory/checks.json.
- Recovery: scripts/Get-FactoryStatus.ps1; initializer copies the entire runtime.
- Original regressions: pwsh -NoProfile -File tests/factory.tests.ps1.
- Reliability: pwsh -NoProfile -File tests/reliability.tests.ps1.
- Final gate: pwsh -NoProfile -File .factory/Verify.ps1 -Profile full.
- Documentation/templates: observable acceptance, independent QA, recovery, and
  opt-in CI; details and limitations in reports/reliability-recovery.md.

## Evidence and review

- Original suite:19passed against refactored engine in standalone run.
- Independent reliability suite:15passed in standalone run; final full gate repeats
  both after the last cleanup/schema/conflict safety changes.
- Fresh read-only reviewer: /root/reliability_review. Runtime findings addressed;
  final review includes the small subsequent hardening/test-safety changes.
- Fresh-context agent: /root/fresh_recovery. Recovered workerB from repo handoff,
  reproduced failure, fixed only owned files, committed8b73b2f, preserved12 unrelated
  file hashes. Coordinator integrated and passed combined recovery fixture gate.
- Evidence under ignored .factory/evidence/, including recovery-rehearsal.json and
  recovery-full-report.json. Failed test fixtures are retained under OS temp.
- Worktrees for docs/tests and the recovery fixture remain attached for inspection.
- Windows worker Job Objects bound child processes; whole-agent60-minute limit
  remains policy. Batch files block. Ignored dependencies/environment are not hashed.

## Final-gate discipline and next action

Finish/commit source, tests, and handoff before the final verification. Any later
edit, staging change, or commit makes prior evidenceSTALE. Keep final output/run
notes in ignored evidence; use the read-only status helper to verify identity.

Exact next action: the user reviews this feature branch and current gate result.
Then refine the hub specification and select a first measurable product milestone.
Existing product kits receive reviewed updates deliberately. No automatic new run,
merge, push, deployment, or remote configuration is authorized by completion.
