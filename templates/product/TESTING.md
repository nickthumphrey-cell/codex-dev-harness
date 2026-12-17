# Product testing plan

Run commands from the product repository root. Product source/tests belong here,
not in the software factory repository. Stack and commands remain pending.

## Command registry

`.factory/checks.json` contains executable names, separate argument arrays,
working directories, profiles, and readiness. Register all applicable automated
checks. Every check belongs to `full`; fast checks also belong to `quick`.
Use `pending` until configured. Use `not-applicable` only with a specific reason
that the reviewer can assess. Neither status proves an executed test.

- Quick: `pwsh -NoProfile -File .factory/Verify.ps1 -Profile quick`
- Before review/merge: `pwsh -NoProfile -File .factory/Verify.ps1 -Profile full`
- Evidence: ignored `.factory/evidence/*.json`; summarize results in `TASK.md`.
- Commands must terminate themselves using framework timeouts where needed.
  The verifier runs serially and records exit codes; it imposes no timeout.

## Test layers and locations

Choose framework conventions at scaffolding; record actual locations below.

| Layer | Suggested location | What it proves | Profile |
| --- | --- | --- | --- |
| Lint/typecheck | Stack config | Static checks; not behavior tests | quick + full |
| Unit | `tests/unit/` or colocated files | Rules, edge cases, invalid input | quick + full |
| Integration | `tests/integration/` | API/storage boundaries and permissions | full |
| End-to-end | `tests/e2e/` | Required journeys in a running app | full |
| Build | Ignored stack build output | Production build completes | full |
| Visual/accessibility | Screenshots + `REVIEW.md` | Usability and presentation | manual + automated |

## Regression and isolation

- For meaningful bugs: reproduce with a focused failing test, fix, run that test
  and affected checks, then full checks on the final integrated state. If
  reproduction is impractical, explain why and give evidence.
- Tests trace to `SPEC.md` IDs and challenge behavior, not mirror implementation.
  Never drop assertions to get green.
- Control clocks/randomness and fixtures. Use disposable local databases and stub
  external services unless a real integration is expressly required. No production
  credentials or customer data.
- Each worktree needs separate dependencies, environment, ports, storage, and
  build output. Worktrees do not isolate network ports or external services.
- Record baseline failures and flaky tests. A rerun is diagnostic evidence, not
  permission to hide failures. Quarantine requires a reason and follow-up; the
  product cannot claim an unqualified passing gate.
- First scaffold must prove clean-checkout setup, a local preview, a working
  build, and at least one real behavior test. Add CI using the same full command
  when a remote/CI provider is explicitly adopted.

## Manual acceptance

For UI products, inspect the main journey, empty/loading/error states, narrow and
wide layouts, keyboard navigation, focus, contrast, and helpful copy. Record
screenshots and issues in `REVIEW.md`. For a CLI/service, substitute help text,
errors, examples, API behavior, and operational setup. Build success or coverage
alone does not prove polish.
