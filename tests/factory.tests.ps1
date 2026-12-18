#requires -Version 7.0
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$factoryRoot = Split-Path -Parent $PSScriptRoot
$pwsh = (Get-Command pwsh -CommandType Application | Select-Object -First 1).Source
$tempParent = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath())
$testRoot = Join-Path $tempParent ('software-factory-tests-' + [guid]::NewGuid().ToString('N'))
$product = Join-Path $testRoot 'product with spaces'
$verifier = Join-Path $factoryRoot '.factory/Verify.ps1'
$passed = 0
$failed = 0

function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}
function Test-Case([string]$Name, [scriptblock]$Body) {
    try {
        & $Body
        $script:passed++
        Write-Output "PASS: $Name"
    } catch {
        $script:failed++
        Write-Output "FAIL: $Name -- $($_.Exception.Message)"
    }
}
function Set-Checks([object[]]$Checks) {
    $policy = @{ version = 1; requiredChecks = @($Checks | ForEach-Object { @{ id = $_.id; profiles = $_.profiles } }); acceptanceCriteria = @(); exclusions = @{} }
    foreach ($entry in $Checks) { if ($entry.status -eq 'not-applicable') { $policy.exclusions[$entry.id] = $entry.reason } }
    $policy | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $product '.factory/requirements.json') -Encoding utf8NoBOM
    @{ version = 1; checks = @($Checks) } | ConvertTo-Json -Depth 10 |
        Set-Content -LiteralPath (Join-Path $product '.factory/checks.json') -Encoding utf8NoBOM
}
function New-Probe([string]$Id = 'probe', [int]$ExitCode = 0) {
    return @{
        id = $Id; profiles = @('quick', 'full'); status = 'ready'
        command = $pwsh; workingDirectory = '.'
        args = @('-NoProfile', '-File', 'probe.ps1', '-Expected', $product, '-Code', "$ExitCode")
    }
}
function Invoke-Gate([int]$ExpectedExit, [string]$Profile = 'full', [switch]$CopiedRunner) {
    $scriptPath = if ($CopiedRunner) { Join-Path $product '.factory/Verify.ps1' } else { $verifier }
    $output = @(& $pwsh -NoProfile -File $scriptPath -ProjectRoot $product -Profile $Profile 2>&1)
    $actualExit = $LASTEXITCODE
    Assert-True ($actualExit -eq $ExpectedExit) "Expected exit $ExpectedExit, got ${actualExit}: $($output -join ' ')"
    $latest = Get-ChildItem -LiteralPath (Join-Path $product '.factory/evidence') -Filter '*.json' |
        Sort-Object LastWriteTimeUtc | Select-Object -Last 1
    Assert-True ($null -ne $latest) 'No evidence file written.'
    return Get-Content -Raw -LiteralPath $latest.FullName | ConvertFrom-Json
}

try {
    New-Item -ItemType Directory -Path $testRoot | Out-Null
    Test-Case 'initializer creates an independent starter, including hidden files, with no commit' {
        $output = @(& $pwsh -NoProfile -File (Join-Path $factoryRoot 'scripts/Initialize-Product.ps1') -Destination $product 2>&1)
        Assert-True ($LASTEXITCODE -eq 0) ($output -join ' ')
        foreach ($file in @('AGENTS.md', 'SPEC.md', 'PLAN.md', 'TASK.md', 'TESTING.md', 'REVIEW.md', 'README.md', '.gitignore', '.factory/checks.json', '.factory/Verify.ps1', '.git')) {
            Assert-True (Test-Path -LiteralPath (Join-Path $product $file)) "Missing generated $file"
        }
        $branch = & git -C $product symbolic-ref --short HEAD
        Assert-True ($branch -eq 'main') 'New product must start on main.'
        $null = & git -C $product rev-parse --verify HEAD 2>&1
        Assert-True ($LASTEXITCODE -ne 0) 'Initializer unexpectedly created a commit.'
    }
    Test-Case 'initializer refuses existing destinations without overwriting user content' {
        $readme = Join-Path $product 'README.md'
        Add-Content -LiteralPath $readme -Value 'user content to preserve'
        $before = Get-Content -Raw -LiteralPath $readme
        $null = & $pwsh -NoProfile -File (Join-Path $factoryRoot 'scripts/Initialize-Product.ps1') -Destination $product 2>&1
        Assert-True ($LASTEXITCODE -ne 0) 'Existing destination was accepted.'
        Assert-True ((Get-Content -Raw -LiteralPath $readme) -ceq $before) 'Existing content changed.'
    }
    Test-Case 'initializer records factory source revision and dirty state' {
        $source = Get-Content -Raw -LiteralPath (Join-Path $product '.factory/source.json') | ConvertFrom-Json
        $expectedHead = & git -C $factoryRoot rev-parse HEAD
        $expectedChanges = @(& git -C $factoryRoot status --porcelain=v1 --untracked-files=all)
        Assert-True ($source.version -eq 1 -and $source.sourceState -eq 'git') 'Missing versioned Git provenance.'
        Assert-True ($source.sourceCommit -ceq $expectedHead) 'Factory revision was not recorded.'
        Assert-True ($source.sourceDirty -eq ($expectedChanges.Count -gt 0)) 'Factory dirty state was not recorded honestly.'
        $remotes = @(& git -C $product remote)
        Assert-True ($remotes.Count -eq 0) 'Generated product must not track the factory remote.'
    }
    Test-Case 'exported factory does not borrow an enclosing repository revision' {
        $container = Join-Path $testRoot 'unrelated parent'
        $export = Join-Path $container 'factory export'
        New-Item -ItemType Directory -Path $export -Force | Out-Null
        foreach ($directory in @('scripts', 'templates')) {
            Copy-Item -LiteralPath (Join-Path $factoryRoot $directory) -Destination $export -Recurse
        }
        New-Item -ItemType Directory -Path (Join-Path $export '.factory') | Out-Null
        foreach ($file in @('Verify.ps1', 'Run-Check.ps1', 'Engine.psm1')) {
            Copy-Item -LiteralPath (Join-Path $factoryRoot ".factory/$file") -Destination (Join-Path $export '.factory')
        }
        foreach ($underParent in @($false, $true)) {
            if ($underParent) {
                $null = & git -C $container init -b main 2>&1
                Assert-True ($LASTEXITCODE -eq 0) 'Could not initialize enclosing fixture.'
                $null = & git -C $container -c user.name=Test -c user.email=test@example.invalid commit --allow-empty -m parent 2>&1
                Assert-True ($LASTEXITCODE -eq 0) 'Could not commit enclosing fixture.'
            }
            $destination = Join-Path $testRoot "export product $underParent"
            $output = @(& $pwsh -NoProfile -File (Join-Path $export 'scripts/Initialize-Product.ps1') -Destination $destination 2>&1)
            Assert-True ($LASTEXITCODE -eq 0) ($output -join ' ')
            $source = Get-Content -Raw -LiteralPath (Join-Path $destination '.factory/source.json') | ConvertFrom-Json
            Assert-True ($source.sourceState -eq 'unavailable' -and $null -eq $source.sourceCommit -and $null -eq $source.sourceDirty) 'Export fabricated Git provenance.'
        }
        $null = & git -C $export init -b main 2>&1
        Assert-True ($LASTEXITCODE -eq 0) 'Could not initialize source fixture.'
        $null = & git -C $export add --all 2>&1
        Assert-True ($LASTEXITCODE -eq 0) 'Could not stage source fixture.'
        $null = & git -C $export -c user.name=Test -c user.email=test@example.invalid commit -m source 2>&1
        Assert-True ($LASTEXITCODE -eq 0) 'Could not commit source fixture.'
        $expectedHead = & git -C $export rev-parse HEAD
        foreach ($state in @('clean', 'untracked', 'staged', 'unstaged')) {
            if ($state -eq 'untracked') { 'new file' | Set-Content (Join-Path $export 'note.txt') }
            if ($state -eq 'staged') {
                $null = & git -C $export add note.txt 2>&1
                Assert-True ($LASTEXITCODE -eq 0) 'Could not stage source change.'
            }
            if ($state -eq 'unstaged') {
                $null = & git -C $export -c user.name=Test -c user.email=test@example.invalid commit -m note 2>&1
                Assert-True ($LASTEXITCODE -eq 0) 'Could not commit note.'
                $expectedHead = & git -C $export rev-parse HEAD
                Add-Content (Join-Path $export 'note.txt') 'edit'
            }
            $destination = Join-Path $testRoot "source $state"
            $output = @(& $pwsh -NoProfile -File (Join-Path $export 'scripts/Initialize-Product.ps1') -Destination $destination 2>&1)
            Assert-True ($LASTEXITCODE -eq 0) ($output -join ' ')
            $source = Get-Content -Raw (Join-Path $destination '.factory/source.json') | ConvertFrom-Json
            Assert-True ($source.sourceCommit -ceq $expectedHead -and $source.sourceDirty -eq ($state -ne 'clean')) "Incorrect $state source provenance."
        }
    }
    Test-Case 'initializer rejects destinations nested inside the factory' {
        # Test a copied factory so a broken guard cannot pollute the real repo.
        # Keep the target outside its template tree to avoid recursive copying.
        $fixtureFactory = Join-Path $testRoot 'nested-factory-fixture'
        foreach ($directory in @('scripts', '.factory', 'templates')) {
            New-Item -ItemType Directory -Path (Join-Path $fixtureFactory $directory) -Force | Out-Null
        }
        Copy-Item -LiteralPath (Join-Path $factoryRoot 'scripts/Initialize-Product.ps1') -Destination (Join-Path $fixtureFactory 'scripts')
        Copy-Item -LiteralPath $verifier -Destination (Join-Path $fixtureFactory '.factory')
        Copy-Item -LiteralPath (Join-Path $factoryRoot 'templates/product') -Destination (Join-Path $fixtureFactory 'templates') -Recurse
        $nested = Join-Path $fixtureFactory 'proposed-product'
        $null = & $pwsh -NoProfile -File (Join-Path $fixtureFactory 'scripts/Initialize-Product.ps1') -Destination $nested 2>&1
        Assert-True ($LASTEXITCODE -ne 0) 'Nested destination accepted.'
        Assert-True (-not (Test-Path -LiteralPath $nested)) 'Rejected destination was created.'
    }
    Test-Case 'copied verifier blocks unconfigured product checks' {
        $report = Invoke-Gate 1 -CopiedRunner
        Assert-True ($report.status -eq 'BLOCKED_OR_FAILED') 'Pending starter reported success.'
        Assert-True (@($report.checks | Where-Object status -eq 'BLOCKED').Count -ge 6) 'Pending checks missing from evidence.'
    }
    @'
param([string]$Expected, [int]$Code)
if ((Get-Location).Path -ne $Expected) { exit 9 }
Write-Output 'probe-output-preserved'
exit $Code
'@ | Set-Content -LiteralPath (Join-Path $product 'probe.ps1') -Encoding utf8NoBOM

    Test-Case 'successful process preserves spaced arguments, working directory, output, and evidence' {
        Set-Checks @((New-Probe))
        $report = Invoke-Gate 0
        Assert-True ($report.checks[0].exitCode -eq 0) 'Exit code missing.'
        Assert-True ($report.checks[0].output -contains 'probe-output-preserved') 'Output missing.'
    }
    Test-Case 'failed child process cannot produce a passing gate' {
        Set-Checks @((New-Probe -ExitCode 7))
        $report = Invoke-Gate 1
        Assert-True ($report.checks[0].status -eq 'FAIL' -and $report.checks[0].exitCode -eq 7) 'Native failure was masked.'
    }
    Test-Case 'pending checks block even alongside a passing command' {
        Set-Checks @((New-Probe), @{ id = 'pending'; status = 'pending'; profiles = @('full') })
        $report = Invoke-Gate 1
        Assert-True (@($report.checks | Where-Object status -eq 'PASS').Count -eq 1) 'Passing check did not run.'
    }
    Test-Case 'missing executables are blocked rather than passed' {
        $check = New-Probe
        $check.command = 'software-factory-nonexistent-executable-2bcf3579'
        Set-Checks @($check)
        $report = Invoke-Gate 1
        Assert-True ($report.checks[0].status -eq 'BLOCKED') 'Missing command was not blocked.'
    }
    Test-Case 'invalid JSON blocks configuration' {
        Set-Content -LiteralPath (Join-Path $product '.factory/checks.json') -Value '{invalid'
        $report = Invoke-Gate 1
        Assert-True ($report.checks[0].id -eq 'configuration') 'Invalid JSON not classified.'
    }
    Test-Case 'duplicate check IDs block configuration' {
        Set-Checks @((New-Probe), (New-Probe))
        $report = Invoke-Gate 1
        Assert-True ($report.checks[0].id -eq 'configuration') 'Duplicate IDs accepted.'
    }
    Test-Case 'not-applicable requires an explanation' {
        Set-Checks @(@{ id = 'excluded'; profiles = @('full'); status = 'not-applicable' })
        $report = Invoke-Gate 1
        Assert-True ($report.checks[0].id -eq 'configuration') 'Unexplained exclusion accepted.'
    }
    Test-Case 'a wholly nonexecuting suite cannot pass' {
        Set-Checks @(@{ id = 'excluded'; profiles = @('full'); status = 'not-applicable'; reason = 'Fixture has no UI.' })
        $report = Invoke-Gate 1
        Assert-True (@($report.checks | Where-Object id -eq 'suite').Count -eq 1) 'Empty execution gate was missed.'
    }
    Test-Case 'justified exclusion may coexist with a real passing check' {
        Set-Checks @((New-Probe), @{ id = 'excluded'; profiles = @('full'); status = 'not-applicable'; reason = 'Fixture has no UI.' })
        $report = Invoke-Gate 0
        Assert-True ($report.checks[1].status -eq 'NOT_APPLICABLE') 'Exclusion evidence missing.'
    }
    Test-Case 'quick selects fast checks while full includes a slower failing check' {
        $slow = New-Probe -Id slow -ExitCode 7
        $slow.profiles = @('full')
        Set-Checks @((New-Probe), $slow)
        $quick = Invoke-Gate 0 -Profile quick
        Assert-True ($quick.checks.Count -eq 1) 'Quick selected the wrong checks.'
        $full = Invoke-Gate 1
        Assert-True ($full.checks.Count -eq 2) 'Full omitted a check.'
    }
    Test-Case 'checks cannot be omitted from the full profile' {
        $check = New-Probe
        $check.profiles = @('quick')
        Set-Checks @($check)
        $report = Invoke-Gate 1
        Assert-True ($report.checks[0].id -eq 'configuration') 'Quick-only entry accepted.'
    }
    Test-Case 'working directories outside the product are blocked' {
        $check = New-Probe
        $check.workingDirectory = '..'
        Set-Checks @($check)
        $report = Invoke-Gate 1
        Assert-True ($report.checks[0].status -eq 'BLOCKED') 'Outside directory accepted.'
    }
    Test-Case 'relative executables resolve inside the configured working directory' {
        $tools = Join-Path $product 'tools'
        New-Item -ItemType Directory -Path $tools | Out-Null
        Copy-Item -LiteralPath (Join-Path $env:SystemRoot 'System32/where.exe') -Destination (Join-Path $tools 'relative-probe.exe')
        Set-Checks @(@{ id = 'relative'; profiles = @('full'); status = 'ready'; command = '.\relative-probe.exe'; args = @('pwsh'); workingDirectory = 'tools' })
        $report = Invoke-Gate 0
        Assert-True (($report.checks[0].output -join ' ') -match 'pwsh') 'Relative executable did not run.'
    }
    Test-Case 'factory full gate detects whitespace defects after staging' {
        $registry = Get-Content -Raw -LiteralPath (Join-Path $factoryRoot '.factory/checks.json') | ConvertFrom-Json
        $stagedCheck = @($registry.checks | Where-Object { '--cached' -in $_.args })
        Assert-True ($stagedCheck.Count -eq 1) 'Factory registry lacks a staged whitespace check.'
        Set-Checks $stagedCheck
        Set-Content -LiteralPath (Join-Path $product 'whitespace.txt') -Value "bad trailing spaces   `n"
        $null = & git -C $product add -- whitespace.txt 2>&1
        Assert-True ($LASTEXITCODE -eq 0) 'Could not stage whitespace fixture.'
        $report = Invoke-Gate 1
        Assert-True ($report.checks[0].status -eq 'FAIL') 'Staged whitespace defect passed.'
    }
    Test-Case 'evidence stays untracked in generated repositories' {
        $ignored = & git -C $product check-ignore .factory/evidence/probe.json
        Assert-True ($LASTEXITCODE -eq 0 -and $ignored) 'Evidence ignore rule missing.'
    }
} finally {
    if (Test-Path -LiteralPath $testRoot) {
        $resolvedTestRoot = (Resolve-Path -LiteralPath $testRoot).Path
        $relativeCleanup = [System.IO.Path]::GetRelativePath($tempParent, $resolvedTestRoot)
        if ([System.IO.Path]::GetDirectoryName($relativeCleanup) -ne '' -or
            -not [System.IO.Path]::GetFileName($resolvedTestRoot).StartsWith('software-factory-tests-')) {
            throw "Refusing cleanup outside the expected temporary directory: $resolvedTestRoot"
        }
        Remove-Item -LiteralPath $resolvedTestRoot -Recurse -Force
    }
}
Write-Output "$passed passed; $failed failed."
if ($failed -gt 0) { exit 1 }
exit 0
