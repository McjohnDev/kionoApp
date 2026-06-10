# Run KoinoApp on USB phone + install on ALL Android emulators (local AVD, remote adb, Firebase streams).
#
# - Emulators: one debug APK build (API 10.0.2.2 + Firebase) → install on every emulator found.
# - USB phone: adb reverse + flutter run (API 127.0.0.1 + Firebase) in this terminal.
#
# Prerequisites:
#   - Backend: cd backend && npm run dev  (port 4000)
#   - Backend .env: FIREBASE_SERVICE_ACCOUNT_PATH for server-side push
#   - USB debugging enabled on phone; emulators running or remote adb connected
#
# Usage:
#   .\scripts\run-phone-usb.ps1
#   .\scripts\run-phone-usb.ps1 -DeviceId 132773749A002529
#   .\scripts\run-phone-usb.ps1 -SkipEmulators          # phone only
#   .\scripts\run-phone-usb.ps1 -SkipPhone              # install emulators only

param(
    [string]$DeviceId = "",
    [int]$Port = 4000,
    [switch]$SkipEmulators,
    [switch]$SkipPhone
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "ensure-dev-tools.ps1")
. (Join-Path $PSScriptRoot "firebase-dart-defines.ps1")
. (Join-Path $PSScriptRoot "discover-android-devices.ps1")

$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"

if (-not (Test-Path $adb)) {
    Write-Error "adb not found. Install Android SDK platform-tools or set ANDROID_HOME."
}

$healthUrl = "http://127.0.0.1:$Port/health"
try {
    $null = Invoke-WebRequest -Uri $healthUrl -UseBasicParsing -Proxy $null -TimeoutSec 3
    Write-Host "Backend OK at $healthUrl"
} catch {
    Write-Error @"
Backend is not running on port $Port.
  cd D:\Projects\KoinoApp\backend
  npm install
  npm run dev
Then retry this script.
"@
}

Write-Host "`n--- Connected Android devices ---"
if ($AndroidEmulators.Count -eq 0) {
    Write-Host "  Emulators: (none - start AVD, or: adb connect HOST:5555 for remote/Firebase)"
} else {
    foreach ($e in $AndroidEmulators) {
        $tag = if ($e.Id -match ':\d+$') { "remote" } else { "local" }
        Write-Host "  [emulator/$tag] $($e.Id) - $($e.Name)"
    }
}
if ($AndroidPhones.Count -eq 0) {
    Write-Host "  Phones: (none)"
} else {
    foreach ($p in $AndroidPhones) {
        Write-Host "  [phone] $($p.Id) - $($p.Name)"
    }
}
Write-Host ""

& (Join-Path $PSScriptRoot "unlock-build.ps1") -ForceKillFlutter
Set-Location (Join-Path $PSScriptRoot "..")

$apk = "build\app\outputs\flutter-apk\app-debug.apk"
$emulatorApi = "http://10.0.2.2:$Port"
$phoneApi = "http://127.0.0.1:$Port"
$builtEmulatorApk = $false

# --- Install on every emulator ---
if (-not $SkipEmulators -and $AndroidEmulators.Count -gt 0) {
    Write-Host "Building debug APK for emulators ($emulatorApi)..."
    flutter build apk --debug `
        --dart-define=API_BASE_URL=$emulatorApi `
        --dart-define=FLUTTER_IMPELLER=0 `
        @FlutterFirebaseDartDefines
    if ($LASTEXITCODE -ne 0) {
        Write-Error @"
Emulator build failed. Stop other flutter run/attach terminals, then:
  .\scripts\unlock-build.ps1 -ForceKillFlutter
"@
    }
    $builtEmulatorApk = $true

    foreach ($emu in $AndroidEmulators) {
        Write-Host "Installing on emulator $($emu.Id) ($($emu.Name))..."
        flutter install --debug -d $emu.Id
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Install failed on $($emu.Id) - device may be offline."
        } else {
            Write-Host "  -> Open KoinoApp on $($emu.Id) manually (API $emulatorApi)." -ForegroundColor DarkGreen
        }
    }
} elseif (-not $SkipEmulators) {
    Write-Warning "No emulators found - skipping emulator install."
    Write-Host "  Start an AVD, or connect remote: adb connect HOST:5555" -ForegroundColor DarkGray
}

if ($SkipPhone) {
    Write-Host "`nDone (emulator install only). Phone skipped (-SkipPhone)."
    exit 0
}

# --- USB phone: pick device ---
$phone = $null
if ($DeviceId) {
    $phone = $AndroidPhones | Where-Object { $_.Id -eq $DeviceId } | Select-Object -First 1
    if (-not $phone) {
        # Allow explicit id even if discovery missed it
        $phone = [PSCustomObject]@{ Id = $DeviceId; Name = $DeviceId; IsEmulator = $false }
    }
} else {
    $phone = $AndroidPhones | Select-Object -First 1
}

if (-not $phone) {
    Write-Error @"
No USB phone found.
  - Enable USB debugging and authorize this PC
  - adb devices
  - flutter devices
  - Or pass -DeviceId SERIAL
  - Use -SkipPhone if you only wanted emulator installs
"@
}

Write-Host "`nUSB phone: adb reverse + flutter run on $($phone.Id) ($phoneApi)..."
& $adb -s $phone.Id reverse "tcp:$Port" "tcp:$Port"
if ($LASTEXITCODE -ne 0) {
    Write-Error "adb reverse failed on $($phone.Id). Check USB cable and 'adb devices'."
}

if ($builtEmulatorApk) {
    Remove-Item -Recurse -Force ".dart_tool\flutter_build" -ErrorAction SilentlyContinue
}

Write-Host "`n=== Phone debug (this terminal) - press r/R/q ==="
if ($AndroidEmulators.Count -gt 0) {
    Write-Host "Emulator(s): use installed app (no hot reload here)." -ForegroundColor DarkGray
}
Write-Host ""

flutter run -d $phone.Id --dart-define=API_BASE_URL=$phoneApi @FlutterFirebaseDartDefines
