# Kit provenance and status improvements

Approved scope: record kit source version, add concise/optional live status,
rename the setup branch to master, and synchronize feature history with origin.
Hosted CI is explanation only; no workflow, merge, or deployment is included.

## Behavior

- Initialize-Product.ps1 writes .factory/source.json schema version 1 with the
  factory HEAD and dirty flag. Clean, staged, unstaged, and untracked source states
  are distinguished honestly. Exported factories record unavailable/null values;
  they never borrow an enclosing repository's identity. No factory remote is
  added to a product, and no update service or automatic overwrite is introduced.
- Get-FactoryStatus.ps1 keeps JSON output and gate exit codes by default. Use
  -Format Summary for gate, Git identity, dirty state, upstream, evidence and next
  action. Default remote comparison is explicitly cached. -CheckRemote performs
  a noninteractive, bounded query (15 seconds by default, configurable 1..120).
  It never fetches or writes refs. Missing/unreachable/unknown/diverged states
  cannot imply sync. An unavailable remote object means unknown ancestry/counts.
  Custom SSH commands are reported unsupported rather than changed or prompted.
- Shared README/testing guidance and the product README describe the interface.

## Independent QA and review

/root/kit_status_qa derived P1-P4/S1-S9 from approved behavior before reading the
implementation. It then reviewed coverage and executed default JSON, summary,
no-upstream live, invalid-argument, and read-only state probes. No blocking finding.
Probes confirmed worktree state, refs, config, and the raw index hash unchanged.

/root/kit_status_review reviewed the complete milestone diff. Findings about
output-stream deadline coverage, noninteractive custom SSH, and URL scheme
classification were fixed. Added regression cases cover sleeping remote helper
termination, file/HTTPS versus SSH classification, and missing cached refs. Final
re-review found no remaining blocker. Review prose is not executed test evidence.

## Commands and limits

- pwsh -NoProfile -File tests/factory.tests.ps1: 21 passed, exit 0.
- pwsh -NoProfile -File tests/reliability.tests.ps1: expanded 18-case suite passed,
  exit 0; final full gate repeats it with the last URL-classification assertions.
  Its registry budget is 600 seconds for the added real-process/local-remote cases;
  per-query timeout assertions and required coverage remain unchanged.
- git diff --check: exit 0.
- Final authoritative gate: pwsh -NoProfile -File .factory/Verify.ps1 -Profile full.
- Read-only status: pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -Format Summary.

Sandboxed runs could not create temporary Git refs and failed; scoped execution
with temporary-repository access was used, preserving the checks. No source test
assertions were weakened. Full-gate logs/reports remain in ignored evidence.
Source provenance is metadata, not a content archive or signature; ignored files
and changes during copying remain outside its guarantee. Remote status and gate
status are separate: current PASS can coexist with an unreachable remote.

## Git handoff

The local chore/factory-setup branch was renamed master at its original commit
93a617f. Feature history is kept separate and is authorized for push. Remote
branch rename needs GitHub account access: SSH Git transport works, but no API
credential or signed-in browser was available. Complete that authenticated rename,
then fetch/prune and point local master at origin/master. Do not merge the feature
work into master without user direction. Read current remote tips and status
rather than treating this prepared handoff as proof of a completed push/rename.
