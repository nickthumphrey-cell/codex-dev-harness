# Verification and regression policy

## Run the gate

Factory scripts and tests currently run on Windows with PowerShell 7 and Git; no test package,
product framework, or model API is required. Generated products run their own
commands from their own worktree. The factory gate proves factory behavior only.

```powershell
pwsh -NoProfile -File tests/factory.tests.ps1
pwsh -NoProfile -File .factory/Verify.ps1 -Profile full
pwsh -NoProfile -File scripts/Get-FactoryStatus.ps1 -ProjectRoot .
```

`quick` supports development; `full` is the integrated milestone gate. The verifier
also accepts `-ProjectRoot <path>` and `-TimeoutSeconds <seconds>` (default 120,
per command). Check entries may override the timeout with `timeoutSeconds` from
1 through 3600. Use realistic framework timeouts as well. A command deadline is
not a deadline for the whole Codex run, and no scheduler restarts an agent.

The regression suite uses disposable product repos under the OS temporary
folder, exercises real child processes, and removes only its verified temporary
paths. It does not modify products, commit, or call a model API. Before whitespace
checks, include intended new files with `git add --intent-to-add -- <files>`;
Git diff checks otherwise omit untracked files.

## Commands and required coverage

`.factory/checks.json` version 1 is trusted executable configuration, not a
sandbox. Review it like code; keep secrets out. Each unique check ID has profiles
including `full` (and optionally `quick`) and status `ready`, `pending`, or
`not-applicable`. A ready command uses an executable and separate argument array:

```json
{
  "id": "unit",
  "profiles": ["quick", "full"],
  "status": "ready",
  "command": "pwsh",
  "args": ["-NoProfile", "-File", "scripts/Test-Unit.ps1"],
  "workingDirectory": ".",
  "timeoutSeconds": 180
}
```

Shell strings are not evaluated. Wrapper scripts must propagate child exit codes;
a wrapper that prints success or swallows failures can defeat the gate.

`.factory/requirements.json` version 1 declares required IDs and profiles,
acceptance-to-check mappings, and justified exclusions. For example:

```json
{
  "version": 1,
  "requiredChecks": [{"id": "unit", "profiles": ["quick", "full"]}],
  "acceptanceCriteria": [{"id": "AC-01", "checks": ["unit"]}],
  "exclusions": {}
}
```

Every required ID must exist in the command registry and include its policy
profiles. Acceptance check references must resolve. A `not-applicable` check
needs the same specific reason in its registry `reason` and the policy's
`exclusions` entry. Removing a check, narrowing its profiles, or changing policy
cannot silently substitute for executing it. Policy changes need human review;
the files and scripts cannot prove that approval occurred. Keep the approval
reference in the handoff/review. The initial product policy names six pending
categories and has no acceptance mappings until the spec is approved.

## Results and their limits

Checks run serially. Nonzero exits fail; missing commands/directories, pending
checks, and invalid configuration block. A command exceeding its limit is
`TIMED_OUT`. An entirely nonexecuting suite cannot pass. All selected checks are
attempted when configuration permits. Reports use these per-check states:
`RUNNING`, `PASS`, `FAIL`, `BLOCKED`, `TIMED_OUT`, `INTERRUPTED`, and
`NOT_APPLICABLE`. Overall states are `RUNNING`, `PASS`, `BLOCKED_OR_FAILED`,
`INTERRUPTED`, or `STALE`.

The runner writes `.factory/evidence/<run-id>.json` with `RUNNING` before executing
checks and replaces it atomically after each check. Separate stdout/stderr logs
live under `.factory/evidence/<run-id>/`. Evidence includes timing, exit codes,
Git commit/branch/dirty state, basic tool versions, and a fingerprint of Git-visible
code, configuration, and runner files. Differences between the start and end fingerprints block it. Ignored
files, installed dependencies, and environment contents are not content-hashed;
current evidence is useful evidence, not a reproducibility or security guarantee.

Verifier exit 0 means a passing executable suite; failures/blockage exit 1.
`Get-FactoryStatus.ps1 -ProjectRoot <path> [-ReportPath <path>]` emits JSON and
returns 0 only for a current `PASS`. It compares the report to current files,
reports stale code/policy as `STALE`, and treats a dead owner's `RUNNING` report as
interrupted without rewriting that evidence. It also reports Git/worktrees,
dirty state, task handoffs, and suggested next actions. Read those hints against
actual state before acting. It does not resume, merge, remove files, or kill PIDs.

`-Format Summary` prints gate, branch/commit, dirty state, upstream comparison,
evidence path, and next action; JSON remains the default. Upstream comparison is
`cached` unless `-CheckRemote` requests a live `git ls-remote` query. Live queries
are noninteractive and bounded by `-RemoteTimeoutSeconds` (default 15, range
1..120). They never fetch or write tracking refs. If a remote tip is absent from
the local object database, counts are null and comparison is `UNKNOWN`; fetch
separately when desired. Equal tips are `SYNCED`; known graphs report `AHEAD`,
`BEHIND`, or `DIVERGED` with counts. Missing upstream/tracking refs, detached HEAD,
missing branches, timeout, and unreachable remotes have explicit states.
SSH queries with custom `GIT_SSH`, `GIT_SSH_COMMAND`, or `core.sshCommand` settings
report `UNSUPPORTED_TRANSPORT` rather than risk a credential prompt or override
the configured transport. The default SSH query uses OpenSSH batch mode.
Remote status is separate from the gate: even an unreachable remote can accompany a
current PASS and exit 0. Consumers must inspect `git.remote.status` to assess sync.

Initialization writes `.factory/source.json` schema version 1 with `sourceState`
(`git` or `unavailable`), `sourceCommit`, and `sourceDirty`. Commit and dirty state
are null for an export without its own committed Git root. Dirty includes staged,
unstaged, and untracked nonignored files; ignored files and transient copy-time
changes are outside this provenance guarantee. Generate from an unchanged clean
checkout when a reproducible source revision matters. Regression tests exercise
clean/dirty and exported/enclosing-repository cases, plus local bare remotes for
cached/live comparisons without relying on GitHub availability.

On parent death the check worker attempts to stop its own command tree and record
interruption. Lost power or forced termination can leave incomplete evidence;
this fails closed and never proves success. Recover using
[the interrupted-run procedure](WORKFLOW.md#recover-an-interrupted-run).

## Independent quality evidence

Before implementation, a QA agent reads the approved spec and derives acceptance,
negative, boundary, and polish cases without reading the implementation. Record
these in the product `QA.md`; label coordinator-derived cases if an independent
agent is unavailable. This prevents implementation choices from silently defining
what counts as correct. After implementation, QA runs those cases, challenges the
tests and omissions, and records findings. Fresh code review is complementary.

Scaffolding must prove clean-checkout setup, a local preview, a build, and a real
behavior test. Configure exact lint/typecheck, unit, integration, end-to-end, and
build commands as applicable. Pending entries must become executed checks or
reviewed exclusions, never placeholder success commands.

For bugs, reproduce with a meaningful failing regression test when feasible,
then fix and verify. Include negative inputs, permissions, failure states, and
boundaries according to risk. Use isolated deterministic fixtures rather than
customer data or unreliable external services. Report baseline failures and
flakiness; reruns do not erase them. Do not weaken assertions or use coverage
percentage as a substitute for behavior.

Before approval, run the full gate after the last integrated fix and map every
acceptance ID to automated or explicit manual evidence. For UI polish inspect
normal/empty/loading/error states, narrow and wide layouts, keyboard/focus,
readable copy, and accessibility expectations from the spec. CLI/services use
help, examples, errors, and operational behavior. Record observed evidence and
remaining limitations in `REVIEW.md`. See [opt-in CI](CI.md) for clean hosted runs
and human merge controls. This factory runs its own hosted gate; generated
products must adopt their own CI and remote rules explicitly.

### Windows command containment

Each command wrapper waits at a startup barrier until assigned to a Windows Job
Object with kill-on-close. Timeout, verifier interruption, worker death, and normal
completion close the job so descendants cannot be intentionally left behind.
A check that leaves output streams open may fail or time out; start previews
separately. If containment cannot be established, the command blocks. Other OSes
are not supported by this worker yet. Use native executables such as node, git,
or pwsh -File; direct .cmd/.bat commands block because Windows batch quoting can
silently change empty or quoted arguments. Package-manager script wrappers must
be explicit, reviewed programs. Native arguments use .NET ArgumentList.

Full output stays in log files. Reports/console include only the last16KiB per
stream. Fingerprints describe Git-visible state at the start/end, not an immutable
snapshot: a transient edit restored before the final capture may escape detection.
Use an unchanged worktree during verification; this is not a tamper-proof sandbox.
