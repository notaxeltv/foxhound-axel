# Build victory.exe (release) with the MSVC toolchain on PATH.
# Usage (from repo root or anywhere):
#   .\scripts\build-victory.ps1
#   .\scripts\build-victory.ps1 -Diag
#   .\scripts\build-victory.ps1 -Install   # also copy beside Play-VIctory.cmd
param(
    [switch]$Diag,
    [switch]$Package,
    [switch]$Install
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo
# Keep artifacts in the repo even when the shell redirects CARGO_TARGET_DIR.
$env:CARGO_TARGET_DIR = Join-Path $repo 'target'

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path $vswhere)) {
    throw 'Visual Studio Build Tools not found. Install with: winget install Microsoft.VisualStudio.2022.BuildTools --override "--add Microsoft.VisualStudio.Workload.VCTools --includeRecommended --passive"'
}
$bt = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $bt) {
    throw 'MSVC VC Tools workload missing. Re-run the Build Tools installer and select "Desktop development with C++".'
}
$vcvars = Join-Path $bt 'VC\Auxiliary\Build\vcvars64.bat'
if (-not (Test-Path $vcvars)) {
    throw "vcvars64.bat not found under $bt"
}

$cargoArgs = if ($Diag) {
    @('build', '--profile', 'diag', '--features', 'diagnostics', '--locked', '-p', 'victory')
} else {
    @('build', '--release', '--locked', '-p', 'victory')
}

$argLine = ($cargoArgs | ForEach-Object {
    if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ }
}) -join ' '

Write-Host "MSVC: $bt"
Write-Host "cargo $argLine"
cmd /c "`"$vcvars`" >nul && cargo $argLine"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$out = if ($Diag) {
    Join-Path $repo 'target\diag\victory.exe'
} else {
    Join-Path $repo 'target\release\victory.exe'
}
if (-not (Test-Path $out)) { throw "build finished but $out missing" }
$hash = (Get-FileHash $out -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Host "Built $out"
Write-Host "SHA-256 $hash"

if ($Install) {
    $installed = Join-Path $repo 'victory-3d-rtx3080.exe'
    Copy-Item $out $installed -Force
    Write-Host "Installed $installed"
}

if ($Package) {
    & (Join-Path $PSScriptRoot 'build-launcher.ps1') -Package
}
