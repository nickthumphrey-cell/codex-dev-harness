#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('quick', 'full')][string]$Profile = 'full',
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [ValidateRange(1, 3600)][int]$TimeoutSeconds = 120
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
Import-Module (Join-Path $PSScriptRoot 'Engine.psm1') -Force
$root = (Resolve-Path -LiteralPath $ProjectRoot).Path
$runId = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfff') + '-' + [guid]::NewGuid().ToString('N')
$evidence = Join-Path $root '.factory/evidence'
$runDirectory = Join-Path $evidence $runId
New-Item -ItemType Directory -Path $runDirectory -Force | Out-Null
$reportPath = Join-Path $evidence "$runId.json"
$owner = @{ pid = $PID; startedAtUtc = (Get-Process -Id $PID).StartTime.ToUniversalTime().ToString('o') }
$results = [Collections.Generic.List[object]]::new()
$report = [ordered]@{
    version = 2; runId = $runId; profile = $Profile; projectRoot = $root; owner = $owner
    status = 'RUNNING'; startedAtUtc = [DateTime]::UtcNow.ToString('o'); completedAtUtc = $null
    startIdentity = $null; endIdentity = $null; checks = @()
}
function Save-Report { $report.checks = $results.ToArray(); Write-FactoryJson $reportPath $report }
Save-Report
$lock = $null
try {
    $lock = [IO.FileStream]::new((Join-Path $evidence 'verify.lock'), [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    $report.startIdentity = Get-FactoryIdentity $root $PSScriptRoot
    Save-Report
    if (@(& git -C $root ls-files --unmerged).Count) { throw 'Resolve the recorded Git integration conflict before verification.' }
    $manifest = Get-Content -Raw -LiteralPath (Join-Path $root '.factory/checks.json') | ConvertFrom-Json
    $policy = Get-Content -Raw -LiteralPath (Join-Path $root '.factory/requirements.json') | ConvertFrom-Json
    Test-FactoryPolicy $manifest $policy
    $selected = @($manifest.checks | Where-Object { $Profile -in $_.profiles })
    if ($selected.Count -eq 0) { throw "No checks selected for $Profile." }
    foreach ($check in $selected) {
        $result = [pscustomobject]@{
            id = $check.id; status = 'BLOCKED'; exitCode = $null; reason = $check.reason
            command = $check.command; args = $check.args; workingDirectory = $check.workingDirectory
            output = @(); stdoutLog = $null; stderrLog = $null; durationMs = 0
        }
        $results.Add($result)
        if ($check.status -eq 'not-applicable') { $result.status = 'NOT_APPLICABLE' }
        elseif ($check.status -eq 'pending') { $result.reason = 'Required check is not configured.' }
        else {
            try {
                $directory = (Resolve-Path -LiteralPath (Join-Path $root $(if ($check.workingDirectory) { $check.workingDirectory } else { '.' }))).Path
                $relative = [IO.Path]::GetRelativePath($root, $directory)
                if ($relative -eq '..' -or $relative.StartsWith('..' + [IO.Path]::DirectorySeparatorChar) -or [IO.Path]::IsPathRooted($relative)) { throw 'Check workingDirectory must stay inside the project.' }
                Push-Location -LiteralPath $directory
                try { $executable = (Get-Command -Name $check.command -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source }
                finally { Pop-Location }
                $result.status = 'RUNNING'
                $result.stdoutLog = Join-Path $runDirectory "$($check.id).stdout.log"
                $result.stderrLog = Join-Path $runDirectory "$($check.id).stderr.log"
                Save-Report
                Write-Output "RUNNING: $($check.id)"
                $requestPath = Join-Path $runDirectory "$($check.id).request.json"
                $resultPath = Join-Path $runDirectory "$($check.id).result.json"
                Write-FactoryJson $requestPath @{
                    executable = $executable; args = @($check.args); directory = $directory; owner = $owner
                    timeoutSeconds = $(if ($check.timeoutSeconds) { $check.timeoutSeconds } else { $TimeoutSeconds })
                    stdoutLog = $result.stdoutLog; stderrLog = $result.stderrLog; resultPath = $resultPath
                }
                $info = [Diagnostics.ProcessStartInfo]::new((Get-Process -Id $PID).Path)
                $info.UseShellExecute = $false; $info.CreateNoWindow = $true
                foreach ($argument in @('-NoProfile', '-File', (Join-Path $PSScriptRoot 'Run-Check.ps1'), '-RequestPath', $requestPath)) { $info.ArgumentList.Add($argument) }
                $worker = [Diagnostics.Process]::Start($info)
                $workerTimer = [Diagnostics.Stopwatch]::StartNew()
                $workerLimit = $(if ($check.timeoutSeconds) { $check.timeoutSeconds } else { $TimeoutSeconds }) + 20
                try {
                    # The worker owns timeout and parent-death cleanup, even if this process is killed.
                    while (-not $worker.WaitForExit(200)) {
                        if ($workerTimer.Elapsed.TotalSeconds -gt $workerLimit) {
                            $worker.Kill($true)
                            [void]$worker.WaitForExit(5000)
                            throw 'Check worker exceeded its execution/startup grace period.'
                        }
                    }
                    if (-not (Test-Path -LiteralPath $resultPath)) { throw 'Check worker exited without a result.' }
                    $finished = Get-Content -Raw -LiteralPath $resultPath | ConvertFrom-Json
                    foreach ($name in @('status', 'exitCode', 'reason', 'durationMs')) { $result.$name = $finished.$name }
                    if ($result.status -eq 'RUNNING') { $result.status = 'INTERRUPTED'; $result.reason = 'Worker stopped before completing the check.' }
                    if ($result.status -eq 'PASS' -and $worker.ExitCode -ne 0) { throw 'Worker exit code disagrees with its result.' }
                } finally { $worker.Dispose() }
                $result.output = @(foreach ($log in @($result.stdoutLog, $result.stderrLog)) {
                    if (Test-Path -LiteralPath $log) { Get-FactoryLogTail $log }
                })
            } catch { $result.status = 'BLOCKED'; $result.reason = $_.Exception.Message }
        }
        Save-Report
        Write-Output "$($result.status): $($result.id)"
        if ($result.reason) { Write-Output $result.reason }
        $result.output | ForEach-Object { Write-Output $_ }
    }
    if (@($results | Where-Object { $_.status -in @('PASS', 'FAIL', 'TIMED_OUT') }).Count -eq 0) {
        $results.Add([pscustomobject]@{ id = 'suite'; status = 'BLOCKED'; reason = 'No executable checks ran.' })
    }
    $report.endIdentity = Get-FactoryIdentity $root $PSScriptRoot
    if ($report.startIdentity.fingerprint -ne $report.endIdentity.fingerprint) {
        $results.Add([pscustomobject]@{ id = 'identity'; status = 'BLOCKED'; reason = 'Code, Git state, tools, policy, or runner changed during verification.' })
    }
} catch {
    $results.Add([pscustomobject]@{ id = 'configuration'; status = 'BLOCKED'; reason = $_.Exception.Message })
    Write-Output ("BLOCKED: " + $_.Exception.Message)
} finally {
    $report.status = if (@($results | Where-Object { $_.status -notin @('PASS', 'NOT_APPLICABLE') }).Count) { 'BLOCKED_OR_FAILED' } else { 'PASS' }
    $report.completedAtUtc = [DateTime]::UtcNow.ToString('o')
    Save-Report
    if ($lock) { $lock.Dispose() }
}
Write-Output "Evidence: $reportPath"
if ($report.status -eq 'PASS') { exit 0 }
exit 1
