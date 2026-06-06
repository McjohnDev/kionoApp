# Run phone + emulator AT THE SAME TIME without parallel "flutter run" compile.
# Builds two APKs sequentially (different API_BASE_URL), installs both, then optional attach.
#
# Prerequisites: backend on :4000, phone USB + emulator running.

param(
    [string]$PhoneId = "132773749A002529",
    [string]$EmulatorId = "emulator-5554"
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "ensure-dev-tools.ps1")
$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
Set-Location (Join-Path $PSScriptRoot "..")

$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
if (-not (Test-Path $adb)) { $adb = "$env:ANDROID_HOME\platform-tools\adb.exe" }

Write-Host "== Sequential builds, both devices run together (no parallel compile) =="
& $PSScriptRoot\repair-flutter-android.ps1 -ForceKillFlutter

Write-Host "`n[1/4] Build APK for USB phone (127.0.0.1 via adb reverse)..."
flutter build apk --debug `
    --dart-define=API_BASE_URL=http://127.0.0.1:4000

Write-Host "`n[2/4] adb reverse + install on phone..."
& $adb -s $PhoneId reverse tcp:4000 tcp:4000
flutter install --debug -d $PhoneId

Write-Host "`n[3/4] Build APK for emulator (10.0.2.2)..."
Remove-Item -Recurse -Force ".dart_tool\flutter_build" -ErrorAction SilentlyContinue
flutter build apk --debug `
    --dart-define=API_BASE_URL=http://10.0.2.2:4000 `
    --dart-define=FLUTTER_IMPELLER=0

Write-Host "`n[4/4] Install on emulator..."
flutter install --debug -d $EmulatorId

Write-Host "`nDone. Both apps installed — open KoinoApp on each device."
Write-Host ""
Write-Host "Backend (separate terminal):"
Write-Host "  cd D:\SChrist\backend"
Write-Host "  .\scripts\start-dev.ps1"
Write-Host "  .\scripts\watch-dev-logs.ps1   # OTP + posts + all API in one tail"
Write-Host ""
Write-Host "Hot reload (ONE device only): flutter attach -d $PhoneId  OR  $EmulatorId"
