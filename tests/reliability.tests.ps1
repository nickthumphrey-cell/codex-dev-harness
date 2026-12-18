#requires -Version 7.0
[CmdletBinding()]
param([string]$FactoryRoot = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$pwsh = (Get-Command pwsh -CommandType Application | Select-Object -First 1).Source
$tempParent = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testRoot = Join-Path $tempParent ('software-factory-reliability-' + [guid]::NewGuid().ToString('N'))
$owned = [Collections.Generic.List[object]]::new()
$passed = 0
$failed = 0

function Assert-True([bool]$Condition, [string]$Message) { if (-not $Condition) { throw $Message } }
function Wait-Until([scriptblock]$Condition, [int]$Seconds = 10) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (& $Condition) { return $true }
        Start-Sleep -Milliseconds 75
    } while ($timer.Elapsed.TotalSeconds -lt $Seconds)
    return $false
}
function Test-Case([string]$Name, [scriptblock]$Body) {
    $firstOwned = $owned.Count
    try { & $Body; $script:passed++; Write-Output "PASS: $Name" }
    catch { $script:failed++; Write-Output "FAIL: $Name -- $($_.Exception.Message)" }
    finally {
        for ($index = $firstOwned; $index -lt $owned.Count; $index++) { Stop-OwnedProcess $owned[$index] }
    }
}
function Stop-OwnedProcess($Handle) {
    try {
        $process = $Handle.Process
        if (-not $process.HasExited -and $process.StartTime.ToUniversalTime() -eq $Handle.StartedAt) {
            $process.Kill($true); $null = $process.WaitForExit(5000)
        }
    } catch { Write-Warning "Could not stop owned test process: $($_.Exception.Message)" }
}
function Write-Json([string]$Path, $Value) {
    $Value | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $Path -Encoding utf8NoBOM
}
function Invoke-Git([string]$Root, [string[]]$Arguments) {
    $output = @(& git -C $Root @Arguments 2>&1)
    if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') failed: $($output -join ' ')" }
    return $output
}
function New-Probe([string]$Id = 'probe', [string]$Script = 'probe.ps1') {
    return @{ id = $Id; profiles = @('quick', 'full'); status = 'ready'; command = $pwsh
        args = @('-NoProfile', '-File', $Script); workingDirectory = '.' }
}
function Set-Checks([string]$Root, [object[]]$Checks) {
    Write-Json (Join-Path $Root '.factory/checks.json') @{ version = 1; checks = @($Checks) }
}
function Set-Policy([string]$Root, [object[]]$Required = @(@{ id = 'probe'; profiles = @('quick', 'full') }), [hashtable]$Exclusions = @{}) {
    Write-Json (Join-Path $Root '.factory/requirements.json') @{
        version = 1; requiredChecks = @($Required)
        acceptanceCriteria = @(@{ id = 'AC-01'; checks = @('probe') }); exclusions = $Exclusions }
}
function Commit-Fixture([string]$Root, [string]$Message = 'fixture baseline') {
    $null = Invoke-Git $Root @('add', '--all')
    $null = Invoke-Git $Root @('-c', 'user.name=Factory reliability test', '-c', 'user.email=factory-test@example.invalid', 'commit', '-m', $Message)
}
function New-Fixture([string]$Name) {
    $root = Join-Path $testRoot $Name
    $null = New-Item -ItemType Directory -Path (Join-Path $root '.factory'), (Join-Path $root 'scripts'), (Join-Path $root '.factory/tasks') -Force
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $FactoryRoot '.factory') -File | Where-Object Extension -in '.ps1', '.psm1') {
        Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $root '.factory')
    }
    $statusSource = Join-Path $FactoryRoot 'scripts/Get-FactoryStatus.ps1'
    if (Test-Path -LiteralPath $statusSource) { Copy-Item -LiteralPath $statusSource -Destination (Join-Path $root 'scripts') }
    '.factory/evidence/' | Set-Content -LiteralPath (Join-Path $root '.gitignore') -Encoding utf8NoBOM
    "Write-Output 'probe-ok'; exit 0" | Set-Content -LiteralPath (Join-Path $root 'probe.ps1') -Encoding utf8NoBOM
    'baseline source' | Set-Content -LiteralPath (Join-Path $root 'source.txt') -Encoding utf8NoBOM
    'Interrupted rehearsal: inspect status before continuing.' | Set-Content -LiteralPath (Join-Path $root 'TASK.md') -Encoding utf8NoBOM
    'Worker handoff: source.txt is the owned input; preserve work.' | Set-Content -LiteralPath (Join-Path $root '.factory/tasks/recovery.md') -Encoding utf8NoBOM
    Set-Checks $root @((New-Probe)); Set-Policy $root
    $null = Invoke-Git $root @('init', '--initial-branch=main')
    Commit-Fixture $root
    return $root
}
function Start-Pwsh([string]$Root, [string[]]$Arguments) {
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $pwsh; $info.WorkingDirectory = $Root; $info.UseShellExecute = $false
    $info.CreateNoWindow = $true; $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
    foreach ($argument in $Arguments) { $info.ArgumentList.Add($argument) }
    $process = [Diagnostics.Process]::new(); $process.StartInfo = $info
    Assert-True ($process.Start()) 'Could not start test process.'
    $handle = [pscustomobject]@{ Process = $process; StartedAt = $process.StartTime.ToUniversalTime()
        Stdout = $process.StandardOutput.ReadToEndAsync(); Stderr = $process.StandardError.ReadToEndAsync() }
    $owned.Add($handle)
    return $handle
}
function Start-Gate([string]$Root, [int]$TimeoutSeconds = 8, [string]$Profile = 'full') {
    return Start-Pwsh $Root @('-NoProfile', '-File', (Join-Path $Root '.factory/Verify.ps1'), '-ProjectRoot', $Root, '-Profile', $Profile, '-TimeoutSeconds', "$TimeoutSeconds")
}
function Complete-Process($Handle, [int]$ExpectedExit, [int]$Seconds = 60) {
    Assert-True (Wait-Until { $Handle.Process.HasExited } $Seconds) "Process exceeded $Seconds seconds test deadline."
    $Handle.Process.WaitForExit()
    $output = $Handle.Stdout.GetAwaiter().GetResult() + $Handle.Stderr.GetAwaiter().GetResult()
    Assert-True ($Handle.Process.ExitCode -eq $ExpectedExit) "Expected exit $ExpectedExit, got $($Handle.Process.ExitCode): $output"
    return $output
}
function Get-ReportPath([string]$Root) {
    $directory = Join-Path $Root '.factory/evidence'
    if (-not (Test-Path -LiteralPath $directory)) { return $null }
    $files = @(Get-ChildItem -LiteralPath $directory -File -Filter '*.json' |
        Where-Object Name -Match '^\d{8}T' | Sort-Object Name)
    if ($files.Count -eq 0) { return $null }
    return $files[-1].FullName
}
function Read-Report([string]$Root) {
    $path = Get-ReportPath $Root
    Assert-True ($null -ne $path) 'No report exists.'
    return Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
}
function Invoke-Gate([string]$Root, [int]$ExpectedExit = 0, [int]$TimeoutSeconds = 8, [string]$Profile = 'full') {
    $null = Complete-Process (Start-Gate $Root $TimeoutSeconds $Profile) $ExpectedExit
    return Read-Report $Root
}
function Invoke-Status([string]$Root, [int]$ExpectedExit, [string]$ReportPath = '', [string[]]$ExtraArguments = @()) {
    $arguments = @('-NoProfile', '-File', (Join-Path $Root 'scripts/Get-FactoryStatus.ps1'), '-ProjectRoot', $Root)
    if ($ReportPath) { $arguments += @('-ReportPath', $ReportPath) }
    $arguments += $ExtraArguments
    $output = Complete-Process (Start-Pwsh $Root $arguments) $ExpectedExit
    try { return $output | ConvertFrom-Json } catch { throw "Status CLI did not return JSON only: $output" }
}
function Get-WorkSnapshot([string]$Root) {
    return (@(Get-ChildItem -LiteralPath $Root -Recurse -Force -File | Where-Object {
        $relative = [IO.Path]::GetRelativePath($Root, $_.FullName)
        -not ($relative -eq '.git' -or $relative.StartsWith('.git' + [IO.Path]::DirectorySeparatorChar))
    } | Sort-Object FullName | ForEach-Object {
        [IO.Path]::GetRelativePath($Root, $_.FullName) + ':' + (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
    }) -join [Environment]::NewLine)
}
function Resolve-Log([string]$Root, [string]$Path) {
    if ([IO.Path]::IsPathRooted($Path)) { return $Path }
    return Join-Path $Root $Path
}
function Register-Descendant([string]$Path) {
    $identity = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    $process = Get-Process -Id $identity.pid -ErrorAction SilentlyContinue
    Assert-True ($null -ne $process -and $process.StartTime.ToUniversalTime().Ticks -eq ([DateTime]$identity.startedAtUtc).ToUniversalTime().Ticks) 'The recorded probe process identity is not running.'
    $owned.Add([pscustomobject]@{ Process = $process; StartedAt = $process.StartTime.ToUniversalTime() })
    return $process
}

try {
    $null = New-Item -ItemType Directory -Path $testRoot
    Test-Case 'summary preserves gate semantics and explains missing or malformed evidence' {
        $root = New-Fixture 'summary status'
        $arguments = @('-NoProfile', '-File', (Join-Path $root 'scripts/Get-FactoryStatus.ps1'), '-ProjectRoot', $root, '-Format', 'Summary')
        $summary = Complete-Process (Start-Pwsh $root $arguments) 1
        Assert-True ($summary -match 'Gate: BLOCKED_OR_FAILED' -and $summary -match 'Remote \(cached\): NO_UPSTREAM') 'Summary omitted blocked gate or no upstream.'
        $null = Invoke-Gate $root
        $summary = Complete-Process (Start-Pwsh $root $arguments) 0
        Assert-True ($summary -match 'Gate: PASS' -and $summary -match 'dirty: False' -and $summary -match 'Git: main @ [a-f0-9]{40}') 'Summary omitted actual Git/gate state.'
        Add-Content (Join-Path $root 'source.txt') 'changed'
        $summary = Complete-Process (Start-Pwsh $root $arguments) 1
        Assert-True ($summary -match 'Gate: STALE' -and $summary -match 'dirty: True') 'Summary hid stale/dirty state.'
        $broken = Join-Path $root '.factory/evidence/broken.json'; '{invalid' | Set-Content $broken
        $summary = Complete-Process (Start-Pwsh $root ($arguments + @('-ReportPath', $broken))) 1
        Assert-True ($summary -match 'Gate: BLOCKED_OR_FAILED' -and $summary -match 'Reason:') 'Malformed evidence reason missing.'
    }
    Test-Case 'live and cached upstream comparison is read-only and handles graph and access states honestly' {
        $root = New-Fixture 'remote status'
        Assert-True ((Invoke-Status $root 1).git.remote.status -eq 'NO_UPSTREAM') 'JSON did not report missing upstream.'
        $remote = Join-Path $testRoot 'bare remote with spaces.git'
        $null = Invoke-Git $testRoot @('init', '--bare', $remote)
        $null = Invoke-Git $root @('remote', 'add', 'origin', $remote)
        $null = Invoke-Git $root @('push', '-u', 'origin', 'main')
        $null = Invoke-Gate $root
        function Assert-Remote([string]$Expected, [int]$GateExit = 1, [switch]$Cached, $Ahead = $null, $Behind = $null) {
            $before = Get-WorkSnapshot $root
            $gitBefore = @(Invoke-Git $root @('show-ref')) + @(Invoke-Git $root @('config', '--local', '--list')) + @(Invoke-Git $root @('status', '--porcelain=v1'))
            $indexBefore = (Get-FileHash (Join-Path $root '.git/index')).Hash
            $options = if ($Cached) { @() } else { @('-CheckRemote', '-RemoteTimeoutSeconds', '3') }
            $status = Invoke-Status $root $GateExit -ExtraArguments $options
            Assert-True ((Get-FileHash (Join-Path $root '.git/index')).Hash -ceq $indexBefore) 'Status changed the Git index.'
            Assert-True ($status.git.remote.status -eq $Expected) "Expected $Expected, got $($status.git.remote | ConvertTo-Json -Compress)"
            Assert-True ($status.git.remote.source -eq $(if ($Cached) { 'cached' } else { 'live' })) 'Comparison freshness mislabeled.'
            Assert-True ($status.git.remote.ahead -eq $Ahead -and $status.git.remote.behind -eq $Behind) 'Wrong ahead/behind counts.'
            $gitAfter = @(Invoke-Git $root @('show-ref')) + @(Invoke-Git $root @('config', '--local', '--list')) + @(Invoke-Git $root @('status', '--porcelain=v1'))
            Assert-True (($gitBefore -join "`n") -ceq ($gitAfter -join "`n")) 'Status changed refs/config/index-visible state.'
            Assert-True ((Get-WorkSnapshot $root) -ceq $before) 'Status changed files/evidence.'
        }
        Assert-Remote SYNCED 0 -Ahead 0 -Behind 0
        Assert-Remote SYNCED 0 -Cached -Ahead 0 -Behind 0
        $null = Invoke-Git $root @('remote', 'set-url', 'origin', (Join-Path $testRoot 'missing.git'))
        Assert-Remote SYNCED 0 -Cached -Ahead 0 -Behind 0
        Assert-Remote UNREACHABLE 0
        $null = Invoke-Git $root @('remote', 'set-url', 'origin', $remote)
        Add-Content (Join-Path $root 'source.txt') 'local change'; Commit-Fixture $root 'local ahead'
        Assert-Remote AHEAD -Ahead 1 -Behind 0
        $other = Join-Path $testRoot 'other clone'
        $null = Invoke-Git $testRoot @('clone', '--branch', 'main', $remote, $other)
        'other change' | Set-Content (Join-Path $other 'other.txt'); Commit-Fixture $other 'remote ahead'
        $null = Invoke-Git $other @('push', 'origin', 'main')
        Assert-Remote UNKNOWN
        Assert-Remote AHEAD -Cached -Ahead 1 -Behind 0
        $null = Invoke-Git $root @('fetch', 'origin')
        Assert-Remote DIVERGED -Ahead 1 -Behind 1
        $null = Invoke-Git $root @('switch', '-c', 'behind', 'origin/main~1')
        $null = Invoke-Git $root @('branch', '--set-upstream-to=origin/main')
        Assert-Remote BEHIND -Ahead 0 -Behind 1
        $null = Invoke-Git $root @('config', 'branch.behind.merge', 'refs/heads/absent')
        Assert-Remote BRANCH_MISSING
        Assert-Remote TRACKING_REF_MISSING -Cached
        $null = Invoke-Git $root @('remote', 'set-url', 'origin', 'git@example.invalid:fixture/repo.git')
        $null = Invoke-Git $root @('config', 'core.sshCommand', 'ssh -i custom-key')
        Assert-Remote UNSUPPORTED_TRANSPORT
        $null = Invoke-Git $root @('config', 'branch.behind.merge', 'refs/heads/main')
        $null = Invoke-Git $root @('remote', 'set-url', 'origin', ([Uri]$remote).AbsoluteUri)
        Assert-Remote BEHIND -Ahead 0 -Behind 1
        $null = Invoke-Git $root @('remote', 'set-url', 'origin', 'https://127.0.0.1:1/fixture.git')
        Assert-Remote UNREACHABLE
        $null = Invoke-Git $root @('switch', '--detach', 'HEAD')
        Assert-Remote DETACHED
    }
    Test-Case 'live upstream query has a deadline and stops its helper tree' {
        $root = New-Fixture 'remote deadline'
        $remote = Join-Path $testRoot 'slow bare remote.git'
        $null = Invoke-Git $testRoot @('init', '--bare', $remote)
        $null = Invoke-Git $root @('remote', 'add', 'origin', $remote)
        $null = Invoke-Git $root @('push', '-u', 'origin', 'main')
        $helper = Join-Path $root '.factory/evidence/slow-helper.ps1'
        $null = New-Item -ItemType Directory -Path (Split-Path $helper) -Force
        @'
@{ pid=$PID; startedAtUtc=(Get-Process -Id $PID).StartTime.ToUniversalTime().ToString('o') } | ConvertTo-Json | Set-Content (Join-Path $PSScriptRoot 'slow-helper.pid')
Start-Sleep -Seconds 30
'@ | Set-Content $helper
        $uploadPack = "'" + $pwsh.Replace('\', '/') + "' -NoProfile -File '" + $helper.Replace('\', '/') + "'"
        $null = Invoke-Git $root @('config', 'remote.origin.uploadpack', $uploadPack)
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $status = Invoke-Status $root 1 -ExtraArguments @('-CheckRemote', '-RemoteTimeoutSeconds', '2')
        Assert-True ($status.git.remote.status -eq 'TIMED_OUT' -and $timer.Elapsed.TotalSeconds -lt 10) 'Live query did not respect its deadline.'
        $identity = Get-Content -Raw (Join-Path (Split-Path $helper) 'slow-helper.pid') | ConvertFrom-Json
        $child = Get-Process -Id $identity.pid -ErrorAction SilentlyContinue
        if ($child -and $child.StartTime.ToUniversalTime().Ticks -ne ([DateTime]$identity.startedAtUtc).ToUniversalTime().Ticks) { $child = $null }
        if ($child) { $owned.Add([pscustomobject]@{ Process = $child; StartedAt = $child.StartTime.ToUniversalTime() }) }
        Assert-True ($null -eq $child -or $child.HasExited) 'Timed-out remote query left its helper alive.'
    }
    Test-Case 'per-check watchdog times out a real sleeper and still attempts the next check' {
        $root = New-Fixture 'check timeout'
        "Write-Output 'sleep-start'; Start-Sleep -Seconds 30" | Set-Content -LiteralPath (Join-Path $root 'sleep.ps1')
        $sleep = New-Probe -Script 'sleep.ps1'; $sleep.timeoutSeconds = 3
        Set-Checks $root @($sleep, (New-Probe -Id after)); Commit-Fixture $root
        $report = Invoke-Gate $root 1
        Assert-True ($report.status -eq 'BLOCKED_OR_FAILED') 'Timeout reported a passing suite.'
        Assert-True (@($report.checks | Where-Object { $_.id -eq 'probe' -and $_.status -eq 'TIMED_OUT' }).Count -eq 1) 'Sleep was not timed out.'
        Assert-True ($report.checks[0].durationMs -lt 23000) 'Per-check timeout did not bound command execution and cleanup.'
        Assert-True ((Get-Content -LiteralPath (Resolve-Log $root $report.checks[0].stdoutLog) -Raw) -match 'sleep-start') 'The sleeping command never actually started.'
        Assert-True (@($report.checks | Where-Object { $_.id -eq 'after' -and $_.status -eq 'PASS' }).Count -eq 1) 'Later serial check was skipped.'
    }
    Test-Case 'suite timeout parameter bounds a check without an override' {
        $root = New-Fixture 'default timeout'
        "Write-Output 'default-sleep-start'; Start-Sleep -Seconds 30" | Set-Content -LiteralPath (Join-Path $root 'probe.ps1'); Commit-Fixture $root
        $report = Invoke-Gate $root 1 -TimeoutSeconds 3
        Assert-True ($report.checks[0].status -eq 'TIMED_OUT') 'TimeoutSeconds was not applied.'
        Assert-True ((Get-Content -LiteralPath (Resolve-Log $root $report.checks[0].stdoutLog) -Raw) -match 'default-sleep-start') 'The sleeping command never actually started.'
    }
    Test-Case 'live stdout stderr and RUNNING checkpoints exist before completion' {
        $root = New-Fixture 'live progress'
        @'
Write-Output 'live-stdout'
[Console]::Error.WriteLine('live-stderr')
Start-Sleep -Seconds 4
'@ | Set-Content -LiteralPath (Join-Path $root 'probe.ps1')
        Commit-Fixture $root
        $handle = Start-Gate $root
        $seen = Wait-Until {
            try {
                $report = Read-Report $root
                $check = @($report.checks | Where-Object id -eq 'probe')[0]
                if ($report.status -ne 'RUNNING' -or $check.status -ne 'RUNNING' -or -not $check.stdoutLog -or -not $check.stderrLog) { return $false }
                return ((Get-Content -LiteralPath (Resolve-Log $root $check.stdoutLog) -Raw) -match 'live-stdout' -and
                    (Get-Content -LiteralPath (Resolve-Log $root $check.stderrLog) -Raw) -match 'live-stderr' -and -not $handle.Process.HasExited)
            } catch { return $false }
        } 10
        Assert-True $seen 'No durable RUNNING report with live separate logs was observed.'
        $null = Complete-Process $handle 0
        $report = Read-Report $root
        Assert-True ($report.status -eq 'PASS' -and $report.owner.pid -eq $handle.Process.Id -and $report.owner.startedAtUtc) 'Final report lacks owner identity or PASS.'
        foreach ($field in @('fingerprint', 'head', 'branch', 'dirty', 'manifestHash', 'policyHash', 'runnerHash', 'tools')) {
            Assert-True ($null -ne $report.startIdentity.$field -and $null -ne $report.endIdentity.$field) "Missing identity field $field."
        }
    }
    Test-Case 'killing the verifier leaves interrupted evidence and stops its command tree' {
        $root = New-Fixture 'parent interruption'
        'Start-Sleep -Seconds 60' | Set-Content -LiteralPath (Join-Path $root 'descendant.ps1')
        @'
$ErrorActionPreference = 'Stop'
$evidence = Join-Path $PSScriptRoot '.factory/evidence'
@{ pid=$PID; startedAtUtc=(Get-Process -Id $PID).StartTime.ToUniversalTime().ToString('o') } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $evidence 'probe.pid')
$info = [Diagnostics.ProcessStartInfo]::new()
$info.FileName = (Get-Process -Id $PID).Path
$info.UseShellExecute = $false
$info.CreateNoWindow = $true
foreach ($argument in @('-NoProfile', '-File', (Join-Path $PSScriptRoot 'descendant.ps1'))) { $info.ArgumentList.Add($argument) }
$child = [Diagnostics.Process]::Start($info)
@{ pid=$child.Id; startedAtUtc=$child.StartTime.ToUniversalTime().ToString('o') } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $evidence 'descendant.pid')
Write-Output 'interrupt-ready'
Start-Sleep -Seconds 60
'@ | Set-Content -LiteralPath (Join-Path $root 'probe.ps1')
        Commit-Fixture $root
        $handle = Start-Gate $root -TimeoutSeconds 30
        $probePid = Join-Path $root '.factory/evidence/probe.pid'
        $descendantPid = Join-Path $root '.factory/evidence/descendant.pid'
        Assert-True (Wait-Until { (Test-Path -LiteralPath $probePid) -and (Test-Path -LiteralPath $descendantPid) } 10) 'Command tree did not start.'
        $probeProcess = Register-Descendant $probePid
        $descendantProcess = Register-Descendant $descendantPid
        $reportPath = Get-ReportPath $root
        $handle.Process.Kill()
        Assert-True (Wait-Until { $probeProcess.HasExited -and $descendantProcess.HasExited } 10) 'Verifier death left its command tree running.'
        Assert-True (Wait-Until {
            $files = @(Get-ChildItem -LiteralPath (Join-Path $root '.factory/evidence') -Recurse -Filter '*.result.json')
            return @($files | Where-Object { try { (Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json).status -eq 'INTERRUPTED' } catch { $false } }).Count -gt 0
        } 10) 'Worker interruption result was not persisted.'
        Assert-True ((Read-Report $root).status -ne 'PASS') 'Killed verifier left passing evidence.'
        $before = Get-WorkSnapshot $root
        $status = Invoke-Status $root 1 $reportPath
        Assert-True ($status.status -eq 'INTERRUPTED') 'Fresh process did not classify the dead report owner as interrupted.'
        Assert-True ($status.report.owner.pid -eq $handle.Process.Id -and $status.git.head -and $status.git.branch -and $null -ne $status.git.worktrees) 'Recovery omitted owner or actual Git state.'
        Assert-True (@($status.handoffs).Count -gt 0 -and $status.nextAction) 'Recovery omitted handoff paths or next action.'
        Assert-True ((Get-WorkSnapshot $root) -ceq $before) 'Read-only status modified project or evidence files.'
    }
    Test-Case 'a prior PASS becomes STALE after tracked and untracked source changes' {
        $root = New-Fixture 'stale identity'
        Assert-True ((Invoke-Gate $root).status -eq 'PASS') 'Baseline did not pass.'
        $current = Invoke-Status $root 0
        Assert-True ($current.status -eq 'PASS' -and $current.currentIdentity.fingerprint) 'Current PASS was not recognized.'
        $source = Join-Path $root 'source.txt'; $original = [IO.File]::ReadAllBytes($source)
        Add-Content -LiteralPath $source -Value 'tracked edit'
        Assert-True ((Invoke-Status $root 1).status -eq 'STALE') 'Tracked source edit retained current PASS.'
        [IO.File]::WriteAllBytes($source, $original)
        'untracked source' | Set-Content -LiteralPath (Join-Path $root 'new-source.txt')
        Assert-True ((Invoke-Status $root 1).status -eq 'STALE') 'Untracked source edit retained current PASS.'
    }
    Test-Case 'missing and malformed report evidence fail closed in a fresh status process' {
        $root = New-Fixture 'invalid evidence'
        Assert-True ((Invoke-Status $root 1).status -eq 'BLOCKED_OR_FAILED') 'Missing evidence produced success.'
        $directory = Join-Path $root '.factory/evidence'
        $null = New-Item -ItemType Directory -Path $directory -Force
        $broken = Join-Path $directory 'broken.json'
        '{malformed' | Set-Content -LiteralPath $broken
        $before = Get-WorkSnapshot $root
        Assert-True ((Invoke-Status $root 1 $broken).status -eq 'BLOCKED_OR_FAILED') 'Malformed report produced success.'
        Assert-True ((Get-WorkSnapshot $root) -ceq $before) 'Status rewrote malformed evidence.'
        $valid = Invoke-Gate $root
        $validPath = Get-ReportPath $root
        $valid.checks = $null
        Write-Json $validPath $valid
        Assert-True ((Invoke-Status $root 1 $validPath).status -eq 'BLOCKED_OR_FAILED') 'Malformed PASS report shape was trusted.'
    }
    Test-Case 'a concurrent verifier is rejected while the original check continues' {
        $root = New-Fixture 'concurrent verifier'
        @'
[IO.File]::AppendAllText((Join-Path $PSScriptRoot '.factory/evidence/invocations.txt'), 'invoked;')
$timer = [Diagnostics.Stopwatch]::StartNew()
while (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.factory/evidence/release'))) {
    if ($timer.Elapsed.TotalSeconds -gt 25) { throw 'Test did not release the check.' }
    Start-Sleep -Milliseconds 75
}
'@ | Set-Content -LiteralPath (Join-Path $root 'probe.ps1')
        Commit-Fixture $root
        $first = Start-Gate $root -TimeoutSeconds 30
        $marker = Join-Path $root '.factory/evidence/invocations.txt'
        Assert-True (Wait-Until { Test-Path -LiteralPath $marker } 10) 'Original command did not start.'
        $originalPath = Get-ReportPath $root
        $second = Invoke-Gate $root 1
        Assert-True ($second.status -eq 'BLOCKED_OR_FAILED') 'Concurrent verifier was not blocked.'
        'release' | Set-Content -LiteralPath (Join-Path $root '.factory/evidence/release')
        $null = Complete-Process $first 0
        $original = Get-Content -LiteralPath $originalPath -Raw | ConvertFrom-Json
        Assert-True ($original.status -eq 'PASS') 'Rejected duplicate disrupted the original run.'
        Assert-True ((Get-Content -LiteralPath $marker -Raw) -ceq 'invoked;') 'Duplicate verifier executed the protected command.'
    }
    Test-Case 'removing a required check or its required quick profile blocks verification' {
        $root = New-Fixture 'required coverage'
        Set-Checks $root @((New-Probe -Id auxiliary))
        Assert-True ((Invoke-Gate $root 1).status -eq 'BLOCKED_OR_FAILED') 'Required check removal was accepted.'
        $probe = New-Probe; $probe.profiles = @('full')
        Set-Checks $root @($probe, (New-Probe -Id auxiliary))
        Assert-True ((Invoke-Gate $root 1 -Profile quick).status -eq 'BLOCKED_OR_FAILED') 'Required profile removal was accepted.'
    }
    Test-Case 'missing null or malformed policy arrays and explicit timeout zero block verification' {
        $root = New-Fixture 'malformed policy arrays'
        foreach ($value in @('missing', 'null')) {
            Set-Policy $root
            $policyPath = Join-Path $root '.factory/requirements.json'
            $policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json -AsHashtable
            if ($value -eq 'missing') { $policy.Remove('requiredChecks') } else { $policy.requiredChecks = $null }
            Write-Json $policyPath $policy
            Assert-True ((Invoke-Gate $root 1).status -eq 'BLOCKED_OR_FAILED') "$value requiredChecks was accepted."
        }
        foreach ($value in @($null, 'probe')) {
            Set-Policy $root
            $policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json -AsHashtable
            $policy.acceptanceCriteria[0].checks = $value
            Write-Json $policyPath $policy
            Assert-True ((Invoke-Gate $root 1).status -eq 'BLOCKED_OR_FAILED') 'Malformed acceptance check mapping was accepted.'
        }
        Set-Policy $root
        $check = New-Probe; $check.timeoutSeconds = 0; Set-Checks $root @($check)
        Assert-True ((Invoke-Gate $root 1).status -eq 'BLOCKED_OR_FAILED') 'Explicit zero timeout was accepted.'
    }
    Test-Case 'native executable arguments preserve empty quoted spaced and literal values' {
        $root = New-Fixture 'native arguments'
        @'
$expected = @('', 'quote"inside', 'space value', '$literal', 'trailing\')
if ($args.Count -ne $expected.Count) { exit 11 }
for ($index = 0; $index -lt $expected.Count; $index++) {
    if ($args[$index] -cne $expected[$index]) { exit 12 }
}
Write-Output 'native-arguments-preserved'
'@ | Set-Content -LiteralPath (Join-Path $root 'arguments.ps1')
        $check = New-Probe -Script 'arguments.ps1'
        $check.args += @('', 'quote"inside', 'space value', '$literal', 'trailing\')
        Set-Checks $root @($check)
        $report = Invoke-Gate $root
        Assert-True ($report.checks[0].output -contains 'native-arguments-preserved') 'Native argument probe did not execute successfully.'
    }
    Test-Case 'direct batch executables are blocked explicitly' {
        $root = New-Fixture 'unsupported batch'
        '@echo off' + [Environment]::NewLine + 'exit /b 0' | Set-Content -LiteralPath (Join-Path $root 'probe.cmd') -Encoding ascii
        $check = New-Probe; $check.command = '.\probe.cmd'; $check.args = @()
        Set-Checks $root @($check)
        $report = Invoke-Gate $root 1
        Assert-True ($report.checks[0].status -eq 'BLOCKED') 'Unsupported batch execution was accepted.'
    }
    Test-Case 'a successful check cannot leave a detached descendant running' {
        $root = New-Fixture 'successful descendant cleanup'
        'Start-Sleep -Seconds 60' | Set-Content -LiteralPath (Join-Path $root 'descendant.ps1')
        @'
$info = [Diagnostics.ProcessStartInfo]::new((Get-Process -Id $PID).Path)
$info.UseShellExecute = $false; $info.CreateNoWindow = $true
$info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
foreach ($argument in @('-NoProfile', '-File', (Join-Path $PSScriptRoot 'descendant.ps1'))) { $info.ArgumentList.Add($argument) }
$child = [Diagnostics.Process]::Start($info)
@{ pid=$child.Id; startedAtUtc=$child.StartTime.ToUniversalTime().ToString('o') } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $PSScriptRoot '.factory/evidence/descendant.pid')
exit 0
'@ | Set-Content -LiteralPath (Join-Path $root 'probe.ps1')
        Commit-Fixture $root
        $report = Invoke-Gate $root
        $idPath = Join-Path $root '.factory/evidence/descendant.pid'
        Assert-True (Test-Path -LiteralPath $idPath) 'Successful probe did not start a real descendant.'
        $identity = Get-Content -LiteralPath $idPath -Raw | ConvertFrom-Json
        $child = Get-Process -Id $identity.pid -ErrorAction SilentlyContinue
        if ($child -and $child.StartTime.ToUniversalTime().Ticks -ne ([DateTime]$identity.startedAtUtc).ToUniversalTime().Ticks) { $child = $null }
        if ($child) { $owned.Add([pscustomobject]@{ Process = $child; StartedAt = $child.StartTime.ToUniversalTime() }) }
        Assert-True ($null -eq $child -or $child.HasExited) 'Successful command left a detached child process running.'
        Assert-True ($report.status -eq 'PASS') 'Successful contained command did not pass.'
    }
    Test-Case 'only exclusions with the exact policy-approved reason can pass' {
        $root = New-Fixture 'policy exclusions'
        $required = @(@{ id = 'probe'; profiles = @('quick', 'full') }, @{ id = 'lint'; profiles = @('full') })
        $excluded = @{ id = 'lint'; profiles = @('full'); status = 'not-applicable'; reason = 'Fixture has no lint target.' }
        Set-Checks $root @((New-Probe), $excluded)
        Set-Policy $root -Required $required -Exclusions @{ lint = $excluded.reason }
        Assert-True ((Invoke-Gate $root).status -eq 'PASS') 'Policy-approved exclusion did not pass with a real check.'
        $excluded.reason = 'A different reason.'; Set-Checks $root @((New-Probe), $excluded)
        Assert-True ((Invoke-Gate $root 1).status -eq 'BLOCKED_OR_FAILED') 'Mismatched exclusion reason was accepted.'
        Set-Policy $root -Required $required
        Assert-True ((Invoke-Gate $root 1).status -eq 'BLOCKED_OR_FAILED') 'Unapproved exclusion was accepted.'
    }
    Test-Case 'source mutation during a check invalidates otherwise successful results' {
        $root = New-Fixture 'mutation during run'
        "Write-Output 'mutation-ready'; Start-Sleep -Seconds 3" | Set-Content -LiteralPath (Join-Path $root 'probe.ps1')
        Commit-Fixture $root
        $handle = Start-Gate $root
        Assert-True (Wait-Until {
            try {
                $running = Read-Report $root
                return $running.startIdentity.fingerprint -and @($running.checks | Where-Object status -eq 'RUNNING').Count -gt 0
            } catch { return $false }
        } 5) 'No running checkpoint was available.'
        Add-Content -LiteralPath (Join-Path $root 'source.txt') -Value 'changed during execution'
        $null = Complete-Process $handle 1
        $report = Read-Report $root
        Assert-True ($report.status -in @('STALE', 'BLOCKED_OR_FAILED')) 'Mutated inputs produced current PASS.'
        Assert-True ($report.startIdentity.fingerprint -ne $report.endIdentity.fingerprint) 'Changed inputs were not recorded.'
    }
    Test-Case 'fresh-process recovery detects a real unresolved Git integration conflict without changing it' {
        $root = New-Fixture 'integration conflict'
        $null = Invoke-Gate $root
        $null = Invoke-Git $root @('switch', '-c', 'worker-a')
        'worker A' | Set-Content -LiteralPath (Join-Path $root 'source.txt'); Commit-Fixture $root 'worker A edit'
        $null = Invoke-Git $root @('switch', 'main')
        $null = Invoke-Git $root @('switch', '-c', 'worker-b')
        'worker B' | Set-Content -LiteralPath (Join-Path $root 'source.txt'); Commit-Fixture $root 'worker B edit'
        $null = & git -C $root -c user.name='Factory reliability test' -c user.email=factory-test@example.invalid merge worker-a 2>&1
        Assert-True ($LASTEXITCODE -ne 0) 'Rehearsal did not create an actual merge conflict.'
        $unmerged = @(& git -C $root ls-files --unmerged)
        Assert-True ((Invoke-Gate $root 1).status -eq 'BLOCKED_OR_FAILED') 'Verifier accepted an unresolved integration conflict.'
        Assert-True ($unmerged.Count -gt 0) 'Merge did not leave unmerged index entries.'
        $before = Get-WorkSnapshot $root; $status = Invoke-Status $root 1
        Assert-True ($status.status -eq 'BLOCKED_OR_FAILED') 'Recovery did not prioritize unresolved Git conflicts.'
        Assert-True ($status.git.branch -eq 'worker-b' -and $status.nextAction) 'Recovery omitted current branch or next action.'
        Assert-True ((Get-WorkSnapshot $root) -ceq $before) 'Recovery changed conflict files or evidence.'
        Assert-True ((@(& git -C $root ls-files --unmerged) -join [Environment]::NewLine) -ceq ($unmerged -join [Environment]::NewLine)) 'Recovery changed the unresolved index.'
    }
} finally {
    foreach ($handle in $owned) { Stop-OwnedProcess $handle }
    if (Test-Path -LiteralPath $testRoot) {
        $resolved = (Resolve-Path -LiteralPath $testRoot).Path
        $relative = [IO.Path]::GetRelativePath($tempParent, $resolved)
        if ([IO.Path]::GetDirectoryName($relative) -ne '' -or -not [IO.Path]::GetFileName($resolved).StartsWith('software-factory-reliability-')) {
            throw "Refusing cleanup outside the verified temporary test directory: $resolved"
        }
        if ($failed -eq 0) { Remove-Item -LiteralPath $resolved -Recurse -Force }
        else { Write-Output "Retained failed rehearsal evidence: $resolved" }
    }
}
Write-Output "$passed passed; $failed failed."
if ($failed -gt 0) { exit 1 }
exit 0
