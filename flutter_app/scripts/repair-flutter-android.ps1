# Fix .filecache locks + stale GeneratedPluginRegistrant (package does not exist).
# Run after pressing 'q' in ALL flutter run terminals.
param([switch]$ForceKillFlutter)

$ErrorActionPreference = "SilentlyContinue"
. (Join-Path $PSScriptRoot "ensure-dev-tools.ps1")
Set-Location (Join-Path $PSScriptRoot "..")
$env:HTTP_PROXY = $env:HTTP_PROXY
$env:HTTPS_PROXY = $env:HTTPS_PROXY

Write-Host "== Repair Flutter Android build =="

& (Join-Path $PSScriptRoot "unlock-build.ps1") @PSBoundParameters

$staleRegistrant = "android\app\src\main\java\io\flutter\plugins\GeneratedPluginRegistrant.java"
if (Test-Path $staleRegistrant) {
    Write-Host "Removing stale $staleRegistrant (will regenerate on build)..."
    Remove-Item -Force $staleRegistrant
}

Write-Host "flutter clean..."
flutter clean 2>&1 | Out-Host

Write-Host "flutter pub get..."
flutter pub get 2>&1 | Out-Host

Write-Host ""
Write-Host "Repair done. Build ONE device at a time, or use .\scripts\run-both-devices.ps1"
