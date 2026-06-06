# Emulator: install debug APK (10.0.2.2). Phone: flutter run (127.0.0.1 + adb reverse).
# No parallel compiles — build emulator APK first, then flutter run on phone only.
param(
    [string]$PhoneId = "132773749A002529",
    [string]$EmulatorId = "emulator-5554",
    [switch]$SkipEmulatorBuild
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "ensure-dev-tools.ps1")
$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
Set-Location (Join-Path $PSScriptRoot "..")

$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
if (-not (Test-Path $adb)) { $adb = "$env:ANDROID_HOME\platform-tools\adb.exe" }

$apk = "build\app\outputs\flutter-apk\app-debug.apk"

if (-not $SkipEmulatorBuild) {
    & $PSScriptRoot\repair-flutter-android.ps1 -ForceKillFlutter
    Write-Host "`n[1/3] Build APK for emulator (10.0.2.2)..."
    flutter build apk --debug `
        --dart-define=API_BASE_URL=http://10.0.2.2:4000 `
        --dart-define=FLUTTER_IMPELLER=0
} elseif (-not (Test-Path $apk)) {
    Write-Error "No APK at $apk — run without -SkipEmulatorBuild"
}

Write-Host "`n[2/3] Install on emulator $EmulatorId..."
flutter install --debug -d $EmulatorId

Write-Host "`n[3/3] USB phone: adb reverse + flutter run..."
$dev = flutter devices 2>&1 | Out-String
if ($dev -notmatch [regex]::Escape($PhoneId)) {
    Write-Warning "Phone $PhoneId not found. Plug in USB, enable debugging, then run:"
    Write-Host "  flutter run -d $PhoneId --dart-define=API_BASE_URL=http://127.0.0.1:4000"
    exit 1
}

& $adb -s $PhoneId reverse tcp:4000 tcp:4000

Write-Host "Emulator: open KoinoApp manually (API 10.0.2.2)."
Write-Host "Phone: starting flutter run..."
flutter run -d $PhoneId --dart-define=API_BASE_URL=http://127.0.0.1:4000
