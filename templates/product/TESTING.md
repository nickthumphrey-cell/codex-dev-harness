# Product testing plan

Run from the product repository root. Stack, source/test locations, and real
commands remain pending. Product code belongs here, separate from the factory.

## Commands, policy, and evidence

- Quick: `pwsh -NoProfile -File .factory/Verify.ps1 -Profile quick`
- Integrated gate: `pwsh -NoProfile -File .factory/Verify.ps1 -Profile full`
- Current status: `pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -ProjectRoot .`
- Evidence: ignored `.factory/evidence/<run-id>.json` and sibling run log folder.

`.factory/checks.json` version 1 registers executable names, separate argument
arrays, working directories, profiles, and readiness. All checks include `full`;
fast checks also include `quick`. The initial six `pending` entries intentionally
block. Register real commands at scaffolding; placeholder success is not evidence.
Wrappers must propagate native failures. Commands run serially with a 120-second
per-command limit by default (`-TimeoutSeconds`); a check's `timeoutSeconds` can
override it from 1 through 3600. This is not a whole-agent watchdog.

`.factory/requirements.json` version 1 preserves required IDs/profiles and maps
acceptance IDs to check IDs. Its empty initial acceptance list awaits the approved
spec. Every required ID must exist with its required profiles. A `not-applicable`
check requires exactly the same specific reason in the registry's `reason` and
policy's `exclusions` entry. Policy/exclusion changes need human review; the
runner cannot prove approval. Record its reference in `REVIEW.md`.

Reports are written before execution and after each check. A missing/pending
check or invalid config blocks; nonzero exits fail; timeouts and interruption
never pass. The status helper returns 0 only for a current PASS and reports stale
Git-visible code/policy or interrupted runs. It does not resume or clean anything.
Fingerprints cover Git-visible code/config/runner, not ignored files, installed
dependencies, or environment contents. Rerun when relevant external state changes.

## Layers and independent QA

Choose native framework conventions at scaffolding and record real locations.

| Layer | Location / command | What it proves | Profile |
| --- | --- | --- | --- |
| Lint/typecheck | Pending | Static checks, not behavior | quick + full |
| Unit | Pending | Rules, boundaries, invalid input | quick + full |
| Integration | Pending | Storage/API boundaries and permissions | full |
| End-to-end | Pending | Required journeys in the running product | full |
| Build | Pending | Production build completes | full |
| Manual/visual/accessibility | `QA.md`, `REVIEW.md` | Observed usability/polish | explicit evidence |

Before implementation, independent QA derives cases from the approved spec in
`QA.md` without reading implementation. Cover normal, negative, boundary, and
polish behavior. Label coordinator-derived cases if independence is unavailable.
After implementation, execute cases, inspect coverage, and record observations.
A fresh read-only reviewer challenges the complete diff and test gaps separately.

## Regression and isolation

For bugs, reproduce with a focused failing regression test when feasible, fix,
rerun that test and affected checks, then full checks on final integrated code.
Explain impractical reproductions. Trace tests to spec IDs; do not mirror code
or drop assertions to get green. Baseline failures and flaky results stay visible;
reruns do not erase them. Quarantine needs a reason and follow-up and prevents an
unqualified passing claim.

Use deterministic clocks/randomness, disposable data, and isolated external
service fixtures. No production data/credentials. Each worktree needs separate
dependencies, environment, ports, storage, and outputs. Confirm service identity
before resolving a port conflict; never kill an unknown listener or stale PID.

First scaffold proves clean setup, preview, build, and a real behavior test.
Before review, full regression must pass after the last integrated fix; map each
acceptance criterion to automated or manual evidence. Inspect the spec's polish
states on supported platforms, including keyboard/focus or corresponding CLI/API
behavior. Build success or coverage alone does not prove polish. CI and remote
required checks remain an opt-in product decision; none is installed initially.

Prepare handoff/review text and commit the intended changes before the final
verification run. Any subsequent edit, staging change, or commit changes identity
and makes prior PASS evidence stale, including edits to TASK.md. After final
verification, use the read-only status command and keep additional run notes in
ignored evidence. Do not edit source just to insert that report's filename.
Windows is the supported worker OS. Commands use native executables, with up to
20 seconds of worker startup/cleanup grace beyond the command deadline; direct
.cmd/.bat commands block. Symlink targets, ignored files, dependencies, and transient
edits restored before final capture are outside the content snapshot. Git submodules
require separate verified checkouts; unresolved integration conflicts block.
