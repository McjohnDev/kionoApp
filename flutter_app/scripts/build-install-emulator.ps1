# Build debug APK for emulator (10.0.2.2) and install. No flutter run — safe while phone uses attach.
# Firebase/FCM: same google-services.json as USB phone builds (see firebase-dart-defines.ps1).
#
# Usage:
#   cd D:\SChrist\flutter_app
#   .\scripts\build-install-emulator.ps1
#   .\scripts\build-install-emulator.ps1 -SkipBuild   # install existing APK only

param(
    [string]$EmulatorId = "emulator-5554",
    [int]$BackendPort = 4000,
    [switch]$SkipBuild,
    [switch]$SkipBackendCheck
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "ensure-dev-tools.ps1")
. (Join-Path $PSScriptRoot "firebase-dart-defines.ps1")
$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
Set-Location (Join-Path $PSScriptRoot "..")

if (-not $SkipBackendCheck) {
    & (Join-Path $PSScriptRoot "check-backend.ps1") -Port $BackendPort
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

& (Join-Path $PSScriptRoot "unlock-build.ps1") -ForceKillFlutter

$apk = "build\app\outputs\flutter-apk\app-debug.apk"
$api = "http://10.0.2.2:$BackendPort"

$devOut = flutter devices 2>&1 | Out-String
if ($devOut -notmatch [regex]::Escape($EmulatorId)) {
    Write-Error "Emulator $EmulatorId not found. Start AVD first: flutter emulators --launch <id>"
}

if (-not $SkipBuild) {
    Write-Host "Building debug APK ($api)..."
    flutter build apk --debug `
        --dart-define=API_BASE_URL=$api `
        --dart-define=FLUTTER_IMPELLER=0 `
        @FlutterFirebaseDartDefines
    if ($LASTEXITCODE -ne 0) {
        Write-Error @"
Build failed. Usually caused by another flutter run/attach/build in a different terminal.
  1. Press 'q' in ALL flutter terminals (phone attach, chrome, etc.)
  2. .\scripts\unlock-build.ps1 -ForceKillFlutter
  3. Retry this script
"@
    }
} elseif (-not (Test-Path $apk)) {
    Write-Error "No APK at $apk - run without -SkipBuild"
}

Write-Host "Installing on $EmulatorId..."
flutter install --debug -d $EmulatorId
Write-Host "Done. Open KoinoApp on the emulator."
