#requires -Version 7.0
function Write-FactoryJson($Path, $Value) {
    $temporary = "$Path.$([guid]::NewGuid().ToString('N')).tmp"
    try {
        $Value | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath $temporary -Encoding utf8NoBOM
        [System.IO.File]::Move($temporary, $Path, $true)
    } finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
    }
}

function Get-FactoryHash([string]$Text) {
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Text)))
}

function Get-FactoryLogTail([string]$Path) {
    $stream = [IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    try {
        [void]$stream.Seek([Math]::Max(0, $stream.Length - 16384), [IO.SeekOrigin]::Begin)
        $buffer = [byte[]]::new(16384)
        $length = $stream.Read($buffer, 0, $buffer.Length)
        [Text.Encoding]::UTF8.GetString($buffer, 0, $length).TrimEnd().Split("`n") | ForEach-Object { $_.TrimEnd("`r") }
    } finally { $stream.Dispose() }
}

function Get-FactoryIdentity([string]$Root, [string]$EngineRoot = $PSScriptRoot) {
    $rootPath = (Resolve-Path -LiteralPath $Root).Path
    $git = (Get-Command git -CommandType Application | Select-Object -First 1).Source
    $head = & $git -C $rootPath rev-parse --verify HEAD 2>$null
    if ($LASTEXITCODE -ne 0) { $head = $null }
    $branch = & $git -C $rootPath symbolic-ref --short -q HEAD 2>$null
    if ($LASTEXITCODE -ne 0) { $branch = '(detached)' }
    $changes = @(& $git -C $rootPath status --porcelain=v1 --untracked-files=all)
    if ($LASTEXITCODE -ne 0) { throw 'ProjectRoot must be a Git working tree.' }
    $paths = ((& $git -C $rootPath ls-files -c -o --exclude-standard -z) -join "`n").Split([char]0, [StringSplitOptions]::RemoveEmptyEntries) |
        Sort-Object -Unique
    $tree = [Text.StringBuilder]::new()
    foreach ($relative in $paths) {
        if ($relative.StartsWith('.factory/evidence/')) { continue }
        $file = Join-Path $rootPath $relative
        if (Test-Path -LiteralPath $file -PathType Container) { throw "Tracked directories/submodules need a separate verification checkout: $relative" }
        $hash = 'DELETED'
        if (Test-Path -LiteralPath $file -PathType Leaf) {
            $entry = Get-Item -LiteralPath $file -Force
            $hash = if ($entry.LinkType) { "LINK:$($entry.LinkTarget)" } else { (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash }
        }
        [void]$tree.AppendLine("$relative`0$hash")
    }
    $hashes = @{}
    foreach ($name in @('checks.json', 'requirements.json')) {
        $file = Join-Path $rootPath ".factory/$name"
        $hashes[$name] = if (Test-Path -LiteralPath $file) { (Get-FileHash -LiteralPath $file).Hash } else { $null }
    }
    $engine = @('Verify.ps1', 'Run-Check.ps1', 'Engine.psm1') | ForEach-Object {
        $file = Join-Path $EngineRoot $_
        if (Test-Path -LiteralPath $file) { "$_`0$((Get-FileHash -LiteralPath $file).Hash)" } else { "$_ MISSING" }
    }
    $index = (& $git -C $rootPath diff --cached --binary --no-ext-diff 2>$null) -join "`n"
    $tools = [ordered]@{ powershell = $PSVersionTable.PSVersion.ToString(); git = (& $git --version); dotnet = [Environment]::Version.ToString(); os = [Environment]::OSVersion.ToString() }
    $node = Get-Command node -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($node) { $tools.node = (& $node.Source --version) }
    $identity = [ordered]@{
        root = $rootPath; head = $head; branch = $branch; dirty = ($changes.Count -gt 0)
        changes = $changes; treeHash = (Get-FactoryHash $tree.ToString()); indexHash = (Get-FactoryHash $index)
        manifestHash = $hashes['checks.json']; policyHash = $hashes['requirements.json']
        runnerHash = (Get-FactoryHash ($engine -join "`n")); tools = $tools
    }
    $identity.fingerprint = Get-FactoryHash ($identity | ConvertTo-Json -Depth 10 -Compress)
    [pscustomobject]$identity
}

function Test-FactoryOwner($Owner) {
    try {
        $process = Get-Process -Id $Owner.pid -ErrorAction Stop
        # ConvertFrom-Json may deserialize ISO timestamps as DateTime values.
        return $process.StartTime.ToUniversalTime().Ticks -eq ([DateTime]$Owner.startedAtUtc).ToUniversalTime().Ticks
    } catch { return $false }
}

function Test-FactoryPolicy($Manifest, $Policy) {
    if ($Manifest.version -ne 1 -or $Manifest.checks -isnot [array] -or $Manifest.checks.Count -eq 0) { throw 'Expected version 1 checks with at least one entry.' }
    if ($Policy.version -ne 1 -or $Policy.requiredChecks -isnot [array] -or $Policy.requiredChecks.Count -eq 0) { throw 'Expected version 1 requirements with requiredChecks.' }
    if ($Policy.acceptanceCriteria -isnot [array] -or ($Policy.exclusions -isnot [pscustomobject] -and $Policy.exclusions -isnot [Collections.IDictionary])) { throw 'Policy needs acceptanceCriteria array and exclusions object.' }
    $checks = @{}
    foreach ($check in $Manifest.checks) {
        if ($check.id -notmatch '^[a-zA-Z0-9][a-zA-Z0-9._-]*$' -or $checks.ContainsKey($check.id)) { throw 'Check IDs must be unique safe file names.' }
        $checks[$check.id] = $check
        if ($check.status -notin @('ready', 'pending', 'not-applicable')) { throw "Invalid status for $($check.id)." }
        if ($check.profiles -isnot [array] -or 'full' -notin $check.profiles -or @($check.profiles | Where-Object { $_ -notin @('quick', 'full') }).Count) { throw "Check $($check.id) must include full, with optional quick." }
        if ('timeoutSeconds' -in $check.PSObject.Properties.Name -and ($check.timeoutSeconds -isnot [long] -and $check.timeoutSeconds -isnot [int] -or $check.timeoutSeconds -lt 1 -or $check.timeoutSeconds -gt 3600)) { throw "Invalid timeoutSeconds for $($check.id)." }
        if ($check.status -eq 'ready' -and ([string]::IsNullOrWhiteSpace($check.command) -or $check.args -isnot [array])) { throw "Check $($check.id) needs command and args array." }
        if ($check.status -eq 'ready' -and @($check.args | Where-Object { $_ -isnot [string] }).Count) { throw "Check $($check.id) arguments must be strings." }
        if ($check.status -eq 'not-applicable') {
            $reason = $Policy.exclusions.($check.id)
            if ([string]::IsNullOrWhiteSpace($check.reason) -or $reason -cne $check.reason) { throw "Check $($check.id) needs a matching policy exclusion reason." }
        }
    }
    $required = @{}
    foreach ($entry in $Policy.requiredChecks) {
        if (-not $checks.ContainsKey($entry.id) -or $required.ContainsKey($entry.id)) { throw "Missing or duplicate required check: $($entry.id)." }
        if ($entry.profiles -isnot [array] -or 'full' -notin $entry.profiles -or @($entry.profiles | Where-Object { $_ -notin @('quick', 'full') }).Count) { throw "Invalid required profiles: $($entry.id)." }
        foreach ($profile in $entry.profiles) { if ($profile -notin $checks[$entry.id].profiles) { throw "Required profile $profile omitted from $($entry.id)." } }
        $required[$entry.id] = $true
    }
    $criteria = @{}
    foreach ($criterion in $Policy.acceptanceCriteria) {
        if ([string]::IsNullOrWhiteSpace($criterion.id) -or $criteria.ContainsKey($criterion.id) -or $criterion.checks -isnot [array] -or $criterion.checks.Count -eq 0) { throw 'Acceptance IDs must be unique with required check mappings.' }
        $criteria[$criterion.id] = $true
        foreach ($id in $criterion.checks) { if (-not $required.ContainsKey($id)) { throw "Acceptance $($criterion.id) refers to nonrequired check $id." } }
    }
}

Export-ModuleMember -Function Write-FactoryJson, Get-FactoryIdentity, Test-FactoryOwner, Test-FactoryPolicy, Get-FactoryLogTail
