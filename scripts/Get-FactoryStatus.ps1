#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot), [string]$ReportPath,
    [ValidateSet('Json', 'Summary')][string]$Format = 'Json',
    [switch]$CheckRemote,
    [ValidateRange(1, 120)][int]$RemoteTimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
Import-Module (Join-Path (Split-Path -Parent $PSScriptRoot) '.factory/Engine.psm1') -Force

function Get-UpstreamStatus($Identity) {
    $comparison = [ordered]@{
        source = $(if ($CheckRemote) { 'live' } else { 'cached' })
        status = 'NO_UPSTREAM'; upstream = $null; checkedAtUtc = $null
        remoteCommit = $null; ahead = $null; behind = $null; reason = $null
    }
    if ($Identity.branch -in @('HEAD', '(detached)') -or -not $Identity.branch) {
        $comparison.status = 'DETACHED'; return $comparison
    }
    $tracking = @(& git -C $root for-each-ref '--format=%(upstream)%09%(upstream:short)%09%(upstream:remotename)%09%(upstream:remoteref)' "refs/heads/$($Identity.branch)")
    if ($LASTEXITCODE -ne 0 -or $tracking.Count -ne 1) { $comparison.status = 'UNAVAILABLE'; return $comparison }
    $fields = $tracking[0] -split "`t", 4
    if (-not $fields[0]) { return $comparison }
    $comparison.upstream = $fields[1]
    if ($CheckRemote) {
        # Query only: never fetch, update refs, or prompt for credentials. Bound
        # network/SSH helpers even when their own connection timeout is longer.
        $info = [Diagnostics.ProcessStartInfo]::new('git')
        $info.UseShellExecute = $false; $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
        $info.Environment['GIT_TERMINAL_PROMPT'] = '0'
        $info.Environment['GCM_INTERACTIVE'] = 'Never'
        $remoteUrl = & git -C $root remote get-url -- $fields[2] 2>$null
        $usesSsh = $remoteUrl -match '^(ssh|git\+ssh)://' -or
            ($remoteUrl -notmatch '^[A-Za-z][A-Za-z0-9+.-]*://' -and $remoteUrl -match '^(?![A-Za-z]:[\\/])[^/\\:]+:.+')
        if ($usesSsh) {
            $sshCommand = & git -C $root config --get core.sshCommand
            if ($env:GIT_SSH_COMMAND -or $env:GIT_SSH -or $sshCommand) {
                $comparison.status = 'UNSUPPORTED_TRANSPORT'
                $comparison.reason = 'Custom SSH commands cannot guarantee a noninteractive query; use cached status or query separately.'
                return $comparison
            }
            $info.Environment['GIT_SSH_COMMAND'] = 'ssh -oBatchMode=yes'
        }
        foreach ($argument in @('-C', $root, 'ls-remote', '--exit-code', '--refs', '--', $fields[2], $fields[3])) { $info.ArgumentList.Add($argument) }
        $process = [Diagnostics.Process]::new(); $process.StartInfo = $info
        try {
            $timer = [Diagnostics.Stopwatch]::StartNew()
            $null = $process.Start()
            $stdout = $process.StandardOutput.ReadToEndAsync(); $stderr = $process.StandardError.ReadToEndAsync()
            if (-not $process.WaitForExit($RemoteTimeoutSeconds * 1000)) {
                $process.Kill($true)
                $comparison.status = 'TIMED_OUT'; $comparison.reason = 'Remote query exceeded its deadline.'
                return $comparison
            }
            # Process exit does not imply EOF if a helper inherited its pipes.
            # Never wait for stream completion outside the same query deadline.
            $remaining = [Math]::Max(0, $RemoteTimeoutSeconds * 1000 - [int]$timer.ElapsedMilliseconds)
            if (-not [Threading.Tasks.Task]::WhenAll([Threading.Tasks.Task[]]@($stdout, $stderr)).Wait($remaining)) {
                $comparison.status = 'TIMED_OUT'; $comparison.reason = 'Remote output streams did not close before the deadline.'
                return $comparison
            }
            $comparison.checkedAtUtc = [DateTime]::UtcNow.ToString('o')
            if ($process.ExitCode -eq 2) { $comparison.status = 'BRANCH_MISSING'; return $comparison }
            if ($process.ExitCode -ne 0) {
                $comparison.status = 'UNREACHABLE'; $comparison.reason = 'Remote query failed; check access and connectivity.'
                return $comparison
            }
            $lines = @($stdout.GetAwaiter().GetResult() -split '\r?\n' | Where-Object { $_ })
            $matched = @($lines | Where-Object { ($_ -split "`t", 2)[1] -ceq $fields[3] })
            if ($matched.Count -ne 1) { $comparison.status = 'UNAVAILABLE'; return $comparison }
            $comparison.remoteCommit = ($matched[0] -split "`t", 2)[0]
        } catch {
            $comparison.status = 'UNREACHABLE'; $comparison.reason = 'Remote query could not complete.'
            return $comparison
        } finally { $process.Dispose() }
    } else {
        $tip = & git -C $root rev-parse --verify $fields[0] 2>$null
        if ($LASTEXITCODE -ne 0) { $comparison.status = 'TRACKING_REF_MISSING'; return $comparison }
        $comparison.remoteCommit = $tip
    }
    if ($comparison.remoteCommit -eq $Identity.head) {
        $comparison.status = 'SYNCED'; $comparison.ahead = 0; $comparison.behind = 0; return $comparison
    }
    $counts = & git -C $root rev-list --left-right --count "$($Identity.head)...$($comparison.remoteCommit)" 2>$null
    if ($LASTEXITCODE -ne 0) {
        $comparison.status = 'UNKNOWN'; $comparison.reason = 'Remote commit is absent locally; ancestry cannot be compared without a separate fetch.'
        return $comparison
    }
    $parts = $counts -split '\s+'
    $comparison.ahead = [int]$parts[0]; $comparison.behind = [int]$parts[1]
    $comparison.status = if ($comparison.ahead -gt 0 -and $comparison.behind -gt 0) { 'DIVERGED' }
        elseif ($comparison.ahead -gt 0) { 'AHEAD' } elseif ($comparison.behind -gt 0) { 'BEHIND' } else { 'SYNCED' }
    return $comparison
}
$priorOptionalLocks = $env:GIT_OPTIONAL_LOCKS
$env:GIT_OPTIONAL_LOCKS = '0'
try {
    $identity = Get-FactoryIdentity $root (Join-Path (Split-Path -Parent $PSScriptRoot) '.factory')
    if (-not $ReportPath) {
        $latest = Get-ChildItem -LiteralPath (Join-Path $root '.factory/evidence') -Filter '*.json' -ErrorAction SilentlyContinue |
            Where-Object Name -Match '^\d{8}T' | Sort-Object Name | Select-Object -Last 1
        if ($latest) { $ReportPath = $latest.FullName }
    }
    $report = if ($ReportPath) { Get-Content -Raw -LiteralPath $ReportPath | ConvertFrom-Json } else { $null }
    $status = if ($report) { $report.status } else { 'BLOCKED_OR_FAILED' }
    if ($status -eq 'PASS' -and ($report.version -ne 2 -or -not $report.completedAtUtc -or $report.checks -isnot [array] -or $report.checks.Count -eq 0 -or
        @($report.checks | Where-Object { $_.status -notin @('PASS', 'NOT_APPLICABLE') -or ($_.status -eq 'PASS' -and $_.exitCode -ne 0) }).Count -gt 0 -or
        @($report.checks | Where-Object status -eq 'PASS').Count -eq 0)) { $status = 'BLOCKED_OR_FAILED' }
    if ($status -eq 'RUNNING' -and -not (Test-FactoryOwner $report.owner)) { $status = 'INTERRUPTED' }
    elseif ($status -eq 'PASS' -and ($report.startIdentity.fingerprint -ne $identity.fingerprint -or $report.endIdentity.fingerprint -ne $identity.fingerprint)) { $status = 'STALE' }
    $conflicts = @(& git -C $root diff --name-only --diff-filter=U)
    if ($conflicts.Count) { $status = 'BLOCKED_OR_FAILED' }
    $handoffs = @(@('TASK.md', 'PLAN.md', 'REVIEW.md', 'QA.md') | ForEach-Object {
        $path = Join-Path $root $_; if (Test-Path -LiteralPath $path) { $path }
    }) + @(Get-ChildItem -LiteralPath (Join-Path $root '.factory/tasks') -Filter '*.md' -File -ErrorAction SilentlyContinue | ForEach-Object FullName)
    $nextAction = switch ($status) {
        'PASS' { 'Review acceptance evidence and obtain human merge approval.' }
        'RUNNING' { 'A verifier owner is active; inspect its logs. Do not start a duplicate run.' }
        'INTERRUPTED' { 'Read partial logs and worker results, inspect Git/handoffs/services, then rerun checks. Never trust a stale PID or overwrite partial work.' }
        'STALE' { 'Source/configuration differs from tested state; rerun verification before relying on this result.' }
        default { 'Inspect findings, unresolved conflicts, logs and handoffs; repair the blocker before continuing.' }
    }
    $result = [ordered]@{
        status = $status; currentIdentity = $identity; reportPath = $ReportPath; report = $report
        git = @{ branch = $identity.branch; head = $identity.head; dirty = $identity.dirty; changes = $identity.changes; conflicts = $conflicts; worktrees = @(& git -C $root worktree list --porcelain); remote = Get-UpstreamStatus $identity }
        handoffs = $handoffs; nextAction = $nextAction
    }
} catch { $result = @{ status = 'BLOCKED_OR_FAILED'; reason = $_.Exception.Message; nextAction = 'Inspect Git, configuration and the report before resuming.' } }
finally { $env:GIT_OPTIONAL_LOCKS = $priorOptionalLocks }
if ($Format -eq 'Json') { $result | ConvertTo-Json -Depth 40 }
else {
    Write-Output "Gate: $($result.status)"
    if ($result.git) {
        Write-Output "Git: $($result.git.branch) @ $($result.git.head) | dirty: $($result.git.dirty)"
        $remote = $result.git.remote
        $countsText = if ($null -ne $remote.ahead) { " | ahead: $($remote.ahead), behind: $($remote.behind)" } else { '' }
        Write-Output "Remote ($($remote.source)): $($remote.status) | upstream: $($remote.upstream)$countsText"
        if ($remote.reason) { Write-Output $remote.reason }
    }
    if ($result.reason) { Write-Output "Reason: $($result.reason)" }
    if ($result.reportPath) { Write-Output "Evidence: $($result.reportPath)" }
    Write-Output "Next: $($result.nextAction)"
}
if ($result.status -eq 'PASS') { exit 0 }
exit 1
