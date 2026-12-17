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
$git = (Get-Command git -CommandType Application -ErrorAction Stop).Source
New-Item -ItemType Directory -Path $target | Out-Null
Get-ChildItem -Force -LiteralPath (Join-Path $factoryRoot 'templates/product') |
    ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $target -Recurse }
Copy-Item -LiteralPath (Join-Path $factoryRoot '.factory/Verify.ps1') -Destination (Join-Path $target '.factory/Verify.ps1')
& $git -C $target init -b main
if ($LASTEXITCODE -ne 0) { throw "Git initialization failed. Files were left for inspection in $target" }
Write-Output "Created product starter: $target"
Write-Output 'Next: supply SPEC.md, approve a direction, then configure real checks. No commit was created.'
