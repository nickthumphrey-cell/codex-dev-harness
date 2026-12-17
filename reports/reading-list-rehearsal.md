# Reading-list factory rehearsal

Result: PASS for this bounded local pilot. App verification finished at
2026-12-17 05:46:19 UTC, about 14 minutes after the 05:32:03 start and well before
the 06:32:03 deadline. Final documentation/checkpointing followed within the limit.

## What was built

Reading Room: a browser-local reading list with title/HTTP(S) link entry,
read/unread status, All/Unread/Read filters, deletion, refresh persistence, helpful
validation/empty states, responsive layout, and keyboard/focus support. No accounts,
backend, sync, model API, deployment, or external content fetching.

Product repository: `C:/Users/nickt/Documents/Projects/reading-list-rehearsal`.
Final local commit: `b4d4dde` on `milestone/reading-list-rehearsal`.
Main remains at scaffold `5eee717`. The product has no remote. Nothing was pushed
or merged into main. Factory implementation files were not changed by this run.

Preview: <http://127.0.0.1:4173>. To restart later, run `npm start` in the product
folder. Its README documents setup, build, test prerequisites, and data limitations.

## Parallel implementation

| Worker | Separate branch / worktree | Commit / integration |
| --- | --- | --- |
| Data and unit tests | `task/reading-list-data`; `C:/Users/nickt/.codex/worktrees/reading-list-data/reading-list-rehearsal` | `c0af949` / `65ae84d` |
| UI | `task/reading-list-ui`; `C:/Users/nickt/.codex/worktrees/reading-list-ui/reading-list-rehearsal` | `f19616d` / `69c81a0` |

Both worktrees were attached to this chat. Workers started from the same scaffold
and frozen API contract, owned disjoint files, and committed locally. The
coordinator integrated them serially without conflicts, then tested the combined
app. Worktrees remain for inspection; use the milestone branch for the final app.

## Controlled regression

The data worker deliberately serialized every item's read flag as false while
keeping live state correct. This exercise was explicit in the plan and handoff.

- Independent regression commit `c8bc13c`: marking an item read then saving and
  loading failed its assertion. Result: 2 passed, 1 failed, process exit 1.
- Fix `ecb6eb6`: serialize validated records without changing read flags. The same
  regression plus the data unit suite passed 14/14, exit 0.
- The browser journey also marks an item read, refreshes, and asserts it remains
  read. Deleted items are verified absent after another refresh.

The defect is fixed on the milestone branch. The historical data worker branch
retains the intentional seed as evidence. Logs and commit/exit-code records live
in the product's ignored `.factory/evidence/regression-{red,green}.{txt,json}`.
This proves the regression-response procedure, not autonomous discovery of an
unknown bug.

## Verification and fresh review

Final full gate: **24 tests passed; 0 failed**.

| Check | Result |
| --- | --- |
| Data unit tests | 11 passed |
| Persistence/server integration tests | 6 passed |
| Browser scenarios against built files | 7 passed on headless Edge 159 |
| JavaScript syntax | 9 files passed |
| Static build | 4 runtime files copied successfully |
| Staged and unstaged whitespace | Both passed |
| Style linter / static type compiler | Explicitly not applicable for this untyped JS pilot; no claim they ran |

Browser coverage includes keyboard submission and Space/Enter toggle/filter/
delete actions with focus assertions, mobile long-title wrapping, unsafe URL and
inert HTML handling, and denied/quota/corrupt browser storage. Desktop 1280px and
mobile 375px screenshots were inspected. No loading state is needed for this
synchronous local app.

A fresh read-only agent independently reviewed the full app and ran 17/17 unit/
integration tests. It found no blocking source issues and suggested the keyboard
coverage extension, which was added and verified. It then confirmed the extension
and command/docs consistency. User preview and merge approval remain pending.

A disposable local clone of app commit `802b174` began without node_modules,
dist, or evidence. `npm ci --ignore-scripts --no-audit --no-fund` and the complete
gate passed, proving setup from the lockfile. The temporary clone was removed
after its reports were copied back. The actual product checkout then passed the
final full gate as well.

Product evidence:

- Full report: `.factory/evidence/20261217T054556493-1616d06ca5fe422d80f55669a9878a65.json`.
- Clean setup: `.factory/evidence/clean-checkout-{summary,report}.json` and `clean-checkout.txt`.
- Screenshots: `.factory/evidence/screenshots/{desktop,mobile}.png`.
- Durable records: `TASK.md`, `PLAN.md`, `TESTING.md`, `REVIEW.md`, and worker handoffs.

Repeat from the product root:

```powershell
npm ci
pwsh -NoProfile -File .factory/Verify.ps1 -Profile full
npm start
```

Browser tests need Playwright Chromium or installed Edge/Chrome; the product
README explains browser setup. Unit/build/runtime app code has no production
package dependencies.

## What this establishes and what remains

The bounded local loop worked with no additional user decisions after approval:
intake, shared contract, two isolated writers, serial integration, deliberate
regression, repair, browser checks, fresh review, clean setup, and a durable handoff.
An initial browser harness locator depended on a changing accessible name; it was
corrected with explicit post-action state assertions rather than weaker checks.

This is evidence for a small static app. It does not establish unattended queues,
execution during sleep, cross-session crash recovery, production data handling,
large-team conflict resolution, broad browser compatibility, or formal accessibility
compliance. No real interrupted/resumed implementation session was exercised.

Next: user reviews the preview/report, then provides the AI safety hub v0 specs
for refinement into measurable acceptance criteria and one first vertical slice.
Do not automatically merge, start a new milestone, or widen the product scope.
