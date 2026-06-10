# Install debug APK on emulator, then run hot-reload debug on USB phone + Chrome.
#
# Why this order?
#   - Emulator gets a one-shot APK (API 10.0.2.2) - open the app manually after install.
#   - Phone uses flutter run (API 127.0.0.1 + adb reverse) in THIS terminal.
#   - Chrome uses flutter run (API localhost:4000) in a NEW terminal (web build ≠ Android build).
#
# Do NOT run two Android builds at once (.filecache lock).
# Chrome (web) is safe in a separate terminal ONLY after the emulator APK build finishes.
#
# Usage:
#   cd D:\SChrist\flutter_app
#   .\scripts\run-emulator-phone-chrome.ps1
#
#   .\scripts\run-emulator-phone-chrome.ps1 -SkipEmulatorBuild   # reuse existing APK
#   .\scripts\run-emulator-phone-chrome.ps1 -SkipChrome          # phone only
#   .\scripts\run-emulator-phone-chrome.ps1 -SkipPhone           # emulator + chrome only

param(
    [string]$PhoneId = "132773749A002529",
    [string]$EmulatorId = "emulator-5554",
    [int]$BackendPort = 4000,
    [switch]$SkipEmulatorBuild,
    [switch]$SkipChrome,
    [switch]$SkipPhone,
    [switch]$SkipBackendCheck
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "ensure-dev-tools.ps1")

$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
$flutterRoot = (Join-Path $PSScriptRoot "..") | Resolve-Path
Set-Location $flutterRoot

$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
if (-not (Test-Path $adb)) { $adb = "$env:ANDROID_HOME\platform-tools\adb.exe" }
if (-not (Test-Path $adb)) { $adb = "$env:ANDROID_SDK_ROOT\platform-tools\adb.exe" }

function Test-FlutterDevice([string]$Id) {
    $out = flutter devices 2>&1 | Out-String
    return $out -match [regex]::Escape($Id)
}

# --- Backend ---
if (-not $SkipBackendCheck) {
    Write-Host "Checking backend on port $BackendPort..."
    & (Join-Path $PSScriptRoot "check-backend.ps1") -Port $BackendPort
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

# --- Unlock stale builds ---
& (Join-Path $PSScriptRoot "unlock-build.ps1") -ForceKillFlutter

$apk = Join-Path $flutterRoot "build\app\outputs\flutter-apk\app-debug.apk"
$emulatorApi = "http://10.0.2.2:$BackendPort"
$phoneApi = "http://127.0.0.1:$BackendPort"
$chromeApi = "http://localhost:$BackendPort"

# --- [1] Emulator: build + install (no flutter run) ---
if (-not $SkipEmulatorBuild) {
    if (-not (Test-FlutterDevice $EmulatorId)) {
        Write-Warning "Emulator $EmulatorId not found. Start AVD in Android Studio, then retry."
        Write-Host "  flutter emulators"
        Write-Host "  flutter emulators --launch <id>"
    } else {
        Write-Host "`n[1/3] Build debug APK for emulator ($emulatorApi)..."
        Write-Host "  (Stop phone flutter run/attach in other terminals first)" -ForegroundColor DarkGray
        flutter build apk --debug `
            --dart-define=API_BASE_URL=$emulatorApi `
            --dart-define=FLUTTER_IMPELLER=0
        if ($LASTEXITCODE -ne 0) {
            Write-Error @"
Emulator build failed (.filecache lock).
  1. Press 'q' in ALL other flutter terminals (phone run/attach, etc.)
  2. .\scripts\unlock-build.ps1 -ForceKillFlutter
  3. .\scripts\build-install-emulator.ps1
Or build emulator only, then Chrome in a third terminal: .\scripts\run-chrome.ps1
"@
        }
    }
} elseif (-not (Test-Path $apk)) {
    Write-Error "No APK at $apk - run without -SkipEmulatorBuild"
}

if (Test-FlutterDevice $EmulatorId) {
    if (Test-Path $apk) {
        Write-Host "`n[2/3] Install on emulator $EmulatorId..."
        flutter install --debug -d $EmulatorId
        Write-Host "  -> Open KoinoApp on the emulator manually."
    }
} else {
    Write-Warning "Emulator $EmulatorId offline - skipped install."
}

# --- [2] Chrome: flutter run in new window (only after Android build succeeded) ---
if (-not $SkipChrome) {
    if (-not (Test-Path $apk)) {
        Write-Warning "Skipping Chrome - no APK built (build may have failed)."
    } else {
    Write-Host "`n[3/3] Starting Chrome debug in a new terminal..."
    $ensureTools = (Join-Path $PSScriptRoot "ensure-dev-tools.ps1") -replace "'", "''"
    $chromeCmd = @"
Set-Location '$($flutterRoot.Path -replace "'", "''")'
. '$ensureTools'
`$env:NO_PROXY = 'localhost,127.0.0.1,::1,10.0.2.2'
Write-Host 'Chrome debug - API_BASE_URL=$chromeApi'
Write-Host 'Press q to quit.' -ForegroundColor DarkGray
flutter run -d chrome --dart-define=API_BASE_URL=$chromeApi
"@
    Start-Process powershell -ArgumentList "-NoExit", "-Command", $chromeCmd
    Write-Host "  -> Chrome window opening (first web build may take a few minutes)."
    Start-Sleep -Seconds 2
    }
}

# --- [3] Phone: flutter run in this terminal ---
if (-not $SkipPhone) {
    if (-not (Test-Path $adb)) {
        Write-Error "adb not found. Install Android SDK platform-tools."
    }

    if (-not (Test-FlutterDevice $PhoneId)) {
        Write-Error @"
USB phone $PhoneId not found.
  - Enable USB debugging and authorize this PC
  - adb devices
  - flutter devices
"@
    }

    Write-Host "`nUSB phone: adb reverse + flutter run ($phoneApi)..."
    & $adb -s $PhoneId reverse "tcp:$BackendPort" "tcp:$BackendPort"
    if ($LASTEXITCODE -ne 0) {
        Write-Error "adb reverse failed. Check USB cable and 'adb devices'."
    }

    # Clear Android build cache if we just built emulator APK (different dart-define).
    if (-not $SkipEmulatorBuild) {
        Remove-Item -Recurse -Force ".dart_tool\flutter_build" -ErrorAction SilentlyContinue
    }

    Write-Host "`n=== Phone debug (this terminal) - press r/R/q ==="
    Write-Host "Emulator: use installed app (no hot reload here)."
    if (-not $SkipChrome) { Write-Host "Chrome: hot reload in the other PowerShell window." }
    Write-Host ""

    flutter run -d $PhoneId --dart-define=API_BASE_URL=$phoneApi
} elseif ($SkipChrome) {
    Write-Host "`nDone (emulator install only)."
} else {
    Write-Host "`nChrome running in other window. Phone skipped (-SkipPhone)."
    Write-Host "Press Enter to close this launcher window."
    Read-Host
}
