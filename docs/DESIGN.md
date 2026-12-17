# Design and capability boundaries

## Why this shape

Separate the reusable factory from product repositories. Keep durable behavior
in a short `AGENTS.md`, detailed process in docs, product state in small explicit
files, and deterministic checking in a script. Each product owns its stack and
tests. This avoids turning the AI safety hub into a permanent dependency of every
future project.

## Codex capabilities and limits

- Codex local clients support ChatGPT sign-in; a personal API key is not required
  for this workflow. API-key billing is separate. [Authentication](https://learn.chatgpt.com/docs/auth).
- Current Codex clients support subagents when requested directly or by applicable
  repository instructions. They consume additional account usage; agent availability
  and concurrency depend on the session. [Subagents](https://developers.openai.com/codex/multi-agent).
- Worktrees give separate coding checkouts; they share Git history and need a
  committed base. They do not isolate services/ports. Native subagents can share a
  working directory, so the coordinator must arrange isolation before parallel
  writing. [Worktrees](https://learn.chatgpt.com/docs/environments/git-worktrees).
- Goal/persistent modes support extended work on supported models/clients, but
  permission and usage limits still apply. This starter does not change model
  settings or enable a mode automatically. [Long-running work](https://learn.chatgpt.com/docs/long-running-work).
- Local scheduled tasks need the computer on and app running for local files.
  No schedule is installed here. Work that must outlive the PC needs separately
  configured hosted/remote execution. [Scheduled tasks](https://learn.chatgpt.com/docs/automations?surface=app).

These are design-time documentation checks, not proof that a scheduler, cloud
environment, or every feature is enabled for this account. Do not infer hosted
execution merely from ChatGPT sign-in or from adding instructions to a repo.

## What we take from Fabro

Fabro defines an actual workflow runtime. This starter adopts its process ideas:
explicit stages and human decisions, check-driven fix loops, parallel work with
result collection, and durable checkpoints. References:

- [Repository and workflow overview](https://github.com/fabro-sh/fabro).
- [Bounded fix loops](https://docs.fabro.sh/tutorials/branch-loop).
- [Checkpointing](https://docs.fabro.sh/execution/checkpoints).
- [Parallel review](https://docs.fabro.sh/tutorials/parallel-review).

Our checks preserve actual exit codes. No Fabro source code was copied and no
Fabro engine/configuration is installed. The small PowerShell implementation is
original; importing a large server/runtime would undermine this starter's scope.

## Revisit Fabro later

Fabro runs as a separate server; it is not a workflow graph executed natively by
the Codex chat interface. Current docs list native Windows as unsupported and
recommend WSL2. Its usual setup configures provider credentials. However, Fabro
also documents an ACP backend whose external agent process owns authentication.
That means "Fabro always needs my own OpenAI API key" is too strong a conclusion.
[Setup/platforms](https://docs.fabro.sh/getting-started/quick-start),
[agent backends](https://docs.fabro.sh/core-concepts/agents).

An ACP adapter using the user's Codex login is a possible future investigation,
not a verified integration here. It would need testing of authentication support,
model/plan rules, stage types that still require API access, cancellation, resume,
isolation, and WSL behavior. Do not copy or export login tokens to make it work.

Adopt a real supervisor only when evidence shows a need: unattended queueing,
machine-enforced budgets, robust crash recovery, scheduled multi-project builds,
or ongoing operation away from this PC. The current milestone supplies a reusable
foundation and test gate, not those operational guarantees.
