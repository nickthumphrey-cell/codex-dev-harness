#requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Destination)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$factoryRoot = Split-Path -Parent $PSScriptRoot
$target = [System.IO.Path]::GetFullPath($Destination, (Get-Location).Path)
if (Test-Path -LiteralPath $target) {
    throw "Destination already exists; nothing changed: $target"
}
$relativeTarget = [System.IO.Path]::GetRelativePath($factoryRoot, $target)
if ($relativeTarget -ne '..' -and
    -not $relativeTarget.StartsWith('..' + [System.IO.Path]::DirectorySeparatorChar) -and
    -not [System.IO.Path]::IsPathRooted($relativeTarget)) {
    throw 'Choose a separate product location outside the factory repository.'
}
$git = (Get-Command git -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
# An exported factory can sit inside an unrelated checkout. Only its own Git
# root may supply provenance; a commit with dirty=true is not a reproducible kit.
$provenance = [ordered]@{ version = 1; sourceCommit = $null; sourceDirty = $null; sourceState = 'unavailable' }
$sourceRoot = & $git -C $factoryRoot rev-parse --show-toplevel 2>$null
if ($LASTEXITCODE -eq 0 -and [IO.Path]::GetFullPath($sourceRoot) -eq [IO.Path]::GetFullPath($factoryRoot)) {
    $sourceCommit = & $git -C $factoryRoot rev-parse --verify HEAD 2>$null
    if ($LASTEXITCODE -eq 0) {
        $sourceChanges = @(& $git -C $factoryRoot status --porcelain=v1 --untracked-files=all 2>$null)
        if ($LASTEXITCODE -ne 0) { throw 'Cannot read factory source state; no product created.' }
        $provenance.sourceCommit = $sourceCommit
        $provenance.sourceDirty = $sourceChanges.Count -gt 0
        $provenance.sourceState = 'git'
    }
}
New-Item -ItemType Directory -Path $target | Out-Null
Get-ChildItem -Force -LiteralPath (Join-Path $factoryRoot 'templates/product') |
    ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $target -Recurse }
foreach ($engineFile in @('Verify.ps1', 'Run-Check.ps1', 'Engine.psm1')) {
    Copy-Item -LiteralPath (Join-Path $factoryRoot ".factory/$engineFile") -Destination (Join-Path $target ".factory/$engineFile")
}
New-Item -ItemType Directory -Path (Join-Path $target 'scripts') -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $factoryRoot 'scripts/Get-FactoryStatus.ps1') -Destination (Join-Path $target 'scripts/Get-FactoryStatus.ps1')
$provenance | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $target '.factory/source.json') -Encoding utf8NoBOM
& $git -C $target init -b main
if ($LASTEXITCODE -ne 0) { throw "Git initialization failed. Files were left for inspection in $target" }
Write-Output "Created product starter: $target"
Write-Output 'Next: supply SPEC.md, approve a direction, then configure real checks. No commit was created.'
