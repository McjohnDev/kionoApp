# Run KoinoApp in Chrome (web). Use AFTER emulator APK is built — not during Android build.
param(
    [int]$BackendPort = 4000,
    [switch]$SkipBackendCheck
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "ensure-dev-tools.ps1")
$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
Set-Location (Join-Path $PSScriptRoot "..")

if (-not $SkipBackendCheck) {
    & (Join-Path $PSScriptRoot "check-backend.ps1") -Port $BackendPort
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

$api = "http://localhost:$BackendPort"
Write-Host "Chrome debug — API_BASE_URL=$api (press q to quit)"
flutter run -d chrome --dart-define=API_BASE_URL=$api
