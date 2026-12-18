#requires -Version 7.0
[CmdletBinding()]
param([string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot), [string]$ReportPath)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
Import-Module (Join-Path (Split-Path -Parent $PSScriptRoot) '.factory/Engine.psm1') -Force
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
        git = @{ branch = $identity.branch; head = $identity.head; dirty = $identity.dirty; changes = $identity.changes; conflicts = $conflicts; worktrees = @(& git -C $root worktree list --porcelain) }
        handoffs = $handoffs; nextAction = $nextAction
    }
} catch { $result = @{ status = 'BLOCKED_OR_FAILED'; reason = $_.Exception.Message; nextAction = 'Inspect Git, configuration and the report before resuming.' } }
$result | ConvertTo-Json -Depth 40
if ($result.status -eq 'PASS') { exit 0 }
exit 1
