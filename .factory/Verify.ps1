#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('quick', 'full')][string]$Profile = 'full',
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$results = [System.Collections.Generic.List[object]]::new()

try {
    $root = (Resolve-Path -LiteralPath $ProjectRoot).Path
    $manifest = Get-Content -Raw -LiteralPath (Join-Path $root '.factory/checks.json') |
        ConvertFrom-Json
    if ($manifest.version -ne 1 -or @($manifest.checks).Count -eq 0) {
        throw 'Expected a version 1 manifest with at least one check.'
    }
    $ids = @{}
    foreach ($check in $manifest.checks) {
        if ([string]::IsNullOrWhiteSpace($check.id) -or $ids.ContainsKey($check.id)) {
            throw 'Check IDs must be nonempty and unique.'
        }
        $ids[$check.id] = $true
        if ($check.status -notin @('ready', 'pending', 'not-applicable')) {
            throw "Invalid status for $($check.id)."
        }
        if (@($check.profiles).Count -eq 0 -or 'full' -notin $check.profiles -or
            @($check.profiles | Where-Object { $_ -notin @('quick', 'full') }).Count -gt 0) {
            throw "Check $($check.id) must include full, with optional quick."
        }
        if ($check.status -eq 'not-applicable' -and [string]::IsNullOrWhiteSpace($check.reason)) {
            throw "Check $($check.id) needs a reason for not-applicable."
        }
        if ($check.status -eq 'ready' -and
            ([string]::IsNullOrWhiteSpace($check.command) -or
             $null -eq $check.args -or $check.args -isnot [array])) {
            throw "Check $($check.id) needs a command and an args array."
        }
    }

    $selected = @($manifest.checks | Where-Object { $Profile -in $_.profiles })
    if ($selected.Count -eq 0) { throw "No checks selected for $Profile." }
    foreach ($check in $selected) {
        $timer = [System.Diagnostics.Stopwatch]::StartNew()
        $result = [ordered]@{
            id = $check.id; status = 'BLOCKED'; exitCode = $null
            command = $check.command; args = $check.args
            workingDirectory = $check.workingDirectory
            reason = $check.reason; output = @(); durationMs = 0
        }
        if ($check.status -eq 'not-applicable') {
            $result.status = 'NOT_APPLICABLE'
        } elseif ($check.status -eq 'pending') {
            if (-not $result.reason) { $result.reason = 'Required check is not configured.' }
        } else {
            $locationPushed = $false
            try {
                $relativeDirectory = if ($check.workingDirectory) { $check.workingDirectory } else { '.' }
                $directory = (Resolve-Path -LiteralPath (Join-Path $root $relativeDirectory)).Path
                $relativePath = [System.IO.Path]::GetRelativePath($root, $directory)
                if ($relativePath -eq '..' -or $relativePath.StartsWith('..' + [System.IO.Path]::DirectorySeparatorChar) -or
                    [System.IO.Path]::IsPathRooted($relativePath)) {
                    throw 'Check workingDirectory must stay inside the project.'
                }
                Push-Location -LiteralPath $directory
                $locationPushed = $true
                $executable = (Get-Command -Name $check.command -CommandType Application -ErrorAction Stop |
                    Select-Object -First 1).Source
                $commandArguments = @($check.args)
                $result.output = @(& $executable @commandArguments 2>&1 | ForEach-Object { "$_" })
                $result.exitCode = $LASTEXITCODE
                $result.status = if ($LASTEXITCODE -eq 0) { 'PASS' } else { 'FAIL' }
            } catch {
                $result.reason = $_.Exception.Message
            } finally {
                if ($locationPushed) { Pop-Location }
            }
        }
        $timer.Stop()
        $result.durationMs = $timer.ElapsedMilliseconds
        $results.Add([pscustomobject]$result)
        Write-Output ("{0}: {1}" -f $result.status, $check.id)
        if ($result.reason) { Write-Output $result.reason }
        $result.output | ForEach-Object { Write-Output $_ }
    }
    if (@($results | Where-Object { $_.status -in @('PASS', 'FAIL') }).Count -eq 0) {
        $results.Add([pscustomobject]@{ id = 'suite'; status = 'BLOCKED'; reason = 'No executable checks ran.' })
    }
} catch {
    $results.Add([pscustomobject]@{ id = 'configuration'; status = 'BLOCKED'; reason = $_.Exception.Message })
    Write-Output ("BLOCKED: " + $_.Exception.Message)
}

$failed = @($results | Where-Object { $_.status -in @('FAIL', 'BLOCKED') }).Count -gt 0
$report = [ordered]@{
    recordedAtUtc = [DateTime]::UtcNow.ToString('o'); profile = $Profile
    projectRoot = $ProjectRoot; status = $(if ($failed) { 'BLOCKED_OR_FAILED' } else { 'PASS' })
    checks = @($results.ToArray())
}
try {
    $evidence = Join-Path $ProjectRoot '.factory/evidence'
    New-Item -ItemType Directory -Path $evidence -Force | Out-Null
    $reportPath = Join-Path $evidence (([DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfff') + '-' + [guid]::NewGuid().ToString('N')) + '.json')
    $report | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $reportPath -Encoding utf8NoBOM
    Write-Output "Evidence: $reportPath"
} catch {
    Write-Output ("BLOCKED: Could not save evidence: " + $_.Exception.Message)
    exit 1
}
if ($failed) { exit 1 }
exit 0
