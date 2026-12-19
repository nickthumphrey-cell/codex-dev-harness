# Hosted CI and safe cleanup milestone

Started 2026-12-19 00:52 UTC (2026-12-18 16:52 Pacific); deadline 01:52 UTC.
One 60-minute milestone. User authorized updating master, safe branch/worktree
cleanup, setting up the recommended hosted CI, observing it pass, then requiring
the successful check. Work started clean on master at 56dfbe2 tracking origin/master.
Implementation branch: codex/hosted-ci; coordinator owns all writes.

## Acceptance and current state

- AC1: local master updated by git fetch --prune origin and git pull --ff-only
  (already current). Previous feature branches were already deleted by the user
  locally/remotely. Only the two retired worker worktrees remained.
- AC2: inspected both workers: no tracked/untracked/ignored changes, no reparse
  points, and no other process using either path. Documentation patch-equivalent;
  original tests integrated with reviewed report-selection refinement and later
  hardening. Archived all 48 files (25 docs, 23 tests), checked every archive-entry
  SHA256, and verified a complete Git bundle before removing the clean worktrees
  with git worktree remove (no force). Removed their superseded worker branches.
  Recovery: .factory/evidence/cleanup-20261219T0052/ includes both ZIP archives,
  per-file manifests, archive-verification.json, and retired-worker-branches.bundle.
  Other product repositories/worktrees and prior evidence remain untouched.
- AC3: add .github/workflows/verify.yml: master push, pull request, and manual
  triggers; Windows, 25-minute job, exact Factory full gate name, immutable action
  pins, read-only token, full verifier, hidden evidence upload even after failure,
  seven-day retention. No test or required-policy exclusions are changed.
- AC4: require the exact check on master only after actual successful hosted
  execution. Preserve existing remote rules and avoid a solo-reviewer lockout.
  Authentication is currently absent in the in-app browser; public runs can be
  inspected without it, but modifying remote protection may require user sign-in.

## QA, review, and validation

Independent QA /root/hosted_ci_qa derived QA-01..QA-10 before implementation:
safe cleanup and recovery, workflow triggers/permissions/deadlines, failure-path
evidence, real hosted results, protection ordering, and final clean synchronized
state. It independently rechecked all 48 ZIP-entry hashes and the Git bundle,
and passed static workflow QA. Fresh reviewer /root/hosted_ci_review reviewed the
complete milestone diff with no blocking findings. Python/PyYAML BaseLoader
parsed the YAML and checked triggers, immutable pins, permission, full command,
job deadline, hidden failure-path evidence and retention: PASS, exit 0.
git diff --check: PASS, exit 0. Actual local/hosted gate results remain authoritative
in evidence; review prose is not test evidence. About 50 minutes remain before
the run deadline at handoff preparation, reserved for execution and remote setup.

Commands completed: git fetch --prune origin (0), git pull --ff-only (0, current),
worker Git status/ignored inventories (clean), git bundle create/verify (0), both
file archive verifications (48/48), git worktree remove (0 for both), and branch
cleanup (0). Official actions/checkout and actions/upload-artifact v7 tags were
resolved live to immutable SHAs. No services were started or killed.

## Final-gate discipline and next action

Prepare/review/commit all intended files, fast-forward master with the authorized
workflow, then run pwsh -NoProfile -File .factory/Verify.ps1 -Profile full on the
final identity. Push master, observe actual GitHub job and artifact, then apply
and re-read the required check on master. Do not require an unproven check.
Do not change source/staging/commits after final verification just to record the
report name: keep later run details and protection observations in ignored
.factory/evidence/. Use the read-only status helper for final gate/sync identity.

If authentication blocks settings, retain the prepared verified workflow and
completed cleanup, hand off GitHub sign-in, and explicitly leave AC4 pending.
Never report remote enforcement from documentation alone. No deployment, paid
plan upgrade, or spending-limit increase is authorized.
