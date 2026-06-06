# Run KoinoApp on the Android emulator (backend on PC localhost:4000).

param(
    [string]$DeviceId = "emulator-5554"
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "ensure-dev-tools.ps1")
$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
$Port = 4000
$healthUrl = "http://127.0.0.1:$Port/health"
try {
    $null = Invoke-WebRequest -Uri $healthUrl -UseBasicParsing -Proxy $null -TimeoutSec 3
    Write-Host "Backend OK at $healthUrl"
} catch {
    Write-Error @"
Backend is not running on port $Port.
  cd D:\SChrist\backend
  npm install
  npm run dev
Then retry this script.
"@
}

& (Join-Path $PSScriptRoot "unlock-build.ps1") -ForceKillFlutter

Set-Location (Join-Path $PSScriptRoot "..")
flutter run -d $DeviceId `
    --dart-define=API_BASE_URL=http://10.0.2.2:4000 `
    --dart-define=FLUTTER_IMPELLER=0
