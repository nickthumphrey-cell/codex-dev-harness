# Current handoff

## Milestone

Prepare this empty repository for local, reviewable Codex work across sessions.

Acceptance criteria:

- Inspect the repository and establish the existing verification baseline.
- Initialize local Git if empty and document the workflow.
- Record verified commands, project state, and the exact next task.
- Keep changes local and leave the setup ready for human review.

## State

- Product: AI safety user hub; specifications will be supplied by the user.
- Authority: agents may code, review, and fix on a task branch; user approves merges.
- Run limit: one milestone, up to 60 minutes; stop on blockers.
- Initial inspection: zero directory entries, no Git repository, no parent
  `AGENTS.md` instructions found along the workspace path.
- Initialized Git on `chore/factory-setup`; no commits, remotes, or application code.
- Added `AGENTS.md`, `README.md`, and this handoff. Setup is complete and ready
  for human review. File contents are unstaged; intent-to-add entries make the
  new files visible to `git diff` without creating a commit.

## Baseline and verification

- PASS: `git --version` returned `git version 2.54.0.windows.1`.
- PASS: initial folder inspection confirmed an empty directory.
- EXPECTED INITIAL FAILURE: `git status --short --branch` and
  `git rev-parse --show-toplevel` reported no Git repository before initialization.
- PASS after initialization: `git status --short --branch` reported an unborn
  `chore/factory-setup` branch.
- NOT APPLICABLE: setup, run, build, lint, and tests. No source, manifests,
  configuration, or command definitions existed to execute.
- ENVIRONMENT ISSUE: sandboxed process startup failed with
  `CreateProcessWithLogonW failed: 1920`; approved execution outside the sandbox
  allowed inspection and Git initialization. This was not a project check failure.
- PASS: `git rev-parse --show-toplevel` returned this repository's absolute path.
- PASS: `git remote -v` returned no remotes; all work remains local.
- PASS: `git diff --check` after `git add --intent-to-add -- AGENTS.md README.md TASK.md`
  checked all three new files with exit 0. `git diff --cached --check` also returned
  0; no file contents are staged.
- PASS: manual review of all three documents against the setup requirements and
  the user's selected loop limits. No unresolved blocking findings.
- Git emitted expected LF-to-CRLF conversion warnings under the existing
  `core.autocrlf=true` setting; whitespace checks passed. Git settings were unchanged.

## Exact next task

Review the user's AI safety user hub specifications. Produce a concise product
brief, identify unresolved requirements, and propose one first implementation
milestone with measurable acceptance criteria. Recommend a stack and define its
setup, run, build, lint, and test commands. Resolve required product decisions
before scaffolding; do not start an unbounded backlog or background runner.
