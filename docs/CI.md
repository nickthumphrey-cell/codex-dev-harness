# Hosted factory verification

The user authorized GitHub Actions for this factory repository. The workflow in
`.github/workflows/verify.yml` runs the existing PowerShell full gate on a fresh
GitHub-hosted Windows runner. It checks this factory, not a generated application.
The initializer still creates no product remote, CI workflow, or branch rules.

## When it runs and what to inspect

- Pull requests targeting `master`, including updates to those pull requests.
- Pushes to `master`, including merged changes.
- Manual dispatch: GitHub Actions tab -> Verify -> Run workflow, once the
  workflow exists on the default branch.

Open the run and its `Factory full gate` job to inspect the verification step.
The job has a 25-minute limit; registered check deadlines remain independent.
The workflow uses read-only repository permissions, disables checkout credential
persistence, and pins GitHub's checkout/upload actions to reviewed commit IDs.
Updating those pins is a deliberate dependency update, not an automatic change.
No model API key, deployment credentials, or added repository secrets are needed.

`verification-evidence` is a downloadable artifact containing only
`.factory/evidence/`, including its hidden directory. Upload is attempted even
upon verification failure, and missing evidence fails the upload step. Artifacts
are retained for seven days. They contain reports and separate logs for diagnosis;
they are not an unlimited backup. Keep secrets and customer data out of checks.

A local PASS does not prove a hosted PASS. Inspect the actual completed run,
commit, job steps, all registered checks, and artifact before claiming hosted
success. Failed, queued, skipped, cancelled, or inaccessible runs are not success.
Start with a real hosted run before making its status check required.

## Required check on master

After a successful hosted run, require the exact `Factory full gate` check on
`master`, selecting GitHub Actions as its source when supported. Preserve any
existing branch rules. Require the branch to be up to date when configuring the
check so changes are tested against current `master`. Block force pushes and
branch deletion. Do not require another person's approval for a solo author
without first arranging an eligible reviewer; authors cannot approve their own
pull requests. Required checks are configured remotely, outside this workflow.

The current remote settings and observed runs are authoritative. `TASK.md` records
the setup handoff; ignored `.factory/evidence/` records later run URLs, check
results, and settings observations without invalidating committed gate evidence.
Do not infer that a protection setting was applied from this documentation alone.

## Future products

Copy/adapt the reviewed workflow only after a product chooses CI. Add approved
runtime and lockfile-based setup, configure the product's real checks/policy, and
observe its own successful hosted run before requiring it. Keep the Windows
runner while using this verifier's Windows Job Object worker. Factory checks and
factory evidence do not establish application correctness.

GitHub Actions usage and storage follow the owning account's plan and settings.
No paid runner, spending limit increase, deployment, or automatic merge is
configured by this workflow. CI executes the registered checks; human review and
product acceptance remain separate responsibilities.
