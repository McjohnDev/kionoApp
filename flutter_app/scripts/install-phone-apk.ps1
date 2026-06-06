# Install debug APK on USB phone (127.0.0.1) — no flutter run compile lock.
# Use when flutter run fails with .filecache. Optional: flutter attach for hot reload.
param(
    [string]$PhoneId = "132773749A002529",
    [switch]$SkipBuild
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "ensure-dev-tools.ps1")
$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
Set-Location (Join-Path $PSScriptRoot "..")

$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$apk = "build\app\outputs\flutter-apk\app-debug.apk"

if (-not $SkipBuild -and -not (Test-Path $apk)) {
    & $PSScriptRoot\repair-flutter-android.ps1 -ForceKillFlutter
    Write-Host "`nBuilding phone APK (API 127.0.0.1)..."
    flutter build apk --debug --dart-define=API_BASE_URL=http://127.0.0.1:4000
} elseif (-not $SkipBuild -and (Test-Path $apk)) {
    Write-Host "Using existing APK at $apk (rebuild: remove file or run repair-flutter-android.ps1 first)"
}

if (-not (Test-Path $apk)) {
    Write-Error "Missing $apk — run without -SkipBuild"
}

$devices = & $adb devices 2>&1 | Out-String
if ($devices -notmatch [regex]::Escape($PhoneId)) {
    Write-Error "Phone $PhoneId not found. Plug in USB, enable debugging, run: adb devices"
}

Write-Host "adb reverse + install..."
& $adb -s $PhoneId reverse tcp:4000 tcp:4000
& $adb -s $PhoneId install -r $apk

Write-Host "`nDone. Open KoinoApp on the phone."
Write-Host "Hot reload (optional): flutter attach -d $PhoneId"
