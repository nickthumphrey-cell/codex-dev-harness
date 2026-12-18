# Opt-in continuous integration

This starter is local-only. It creates no remote, workflow, required status check,
branch protection, or deployment. Adopting CI is a deliberate product decision;
a local script cannot enforce a human merge gate.

After choosing a remote/provider, review a workflow for that repository. For
GitHub Actions, this sample runs the same PowerShell 7 full gate on a clean
Windows checkout. Save it as `.github/workflows/verify.yml` only when CI adoption
is authorized; this document does not install or publish it.

```yaml
name: Verify
on: [push, pull_request]
jobs:
  full:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v4
      # Add the product's approved runtime and lockfile-based setup here.
      - name: Full gate
        shell: pwsh
        run: pwsh -NoProfile -File .factory/Verify.ps1 -Profile full
      - name: Preserve evidence
        if: always()
        uses: actions/upload-artifact@v4
        with:
          name: verification-evidence
          path: .factory/evidence/
```

Review/pin third-party action revisions under the product's dependency policy
before adoption. Products must add real runtime/dependency setup; the factory
itself needs only the runner's Git and PowerShell. Keep secrets out of commands
and reports. Hosted evidence retention/access is a separate choice from ignored
local evidence.

Once the job has executed, the repository owner may opt into branch protection
or rulesets requiring its exact status check and a human approving review. Review
bypass settings and who can change workflows or policy. These controls require
remote configuration and permissions; none is automatically enabled here. A
green gate verifies configured behavior, not human approval, product completeness,
or authority to merge, push, or deploy.
