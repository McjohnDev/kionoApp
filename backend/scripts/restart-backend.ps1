# Stop whatever holds port 4000, then start npm run dev in THIS terminal (OTP logs visible here).
param([int]$Port = 4000)

$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
$ErrorActionPreference = "Stop"

$lines = netstat -ano | Select-String "LISTENING" | Select-String ":$Port\s"
if ($lines) {
    $pids = $lines | ForEach-Object {
        ($_ -split '\s+')[-1]
    } | Select-Object -Unique
    foreach ($procId in $pids) {
        if ($procId -match '^\d+$' -and [int]$procId -gt 0) {
            Write-Host "Stopping PID $procId on port $Port..."
            taskkill /PID $procId /F 2>$null
        }
    }
    Start-Sleep -Seconds 1
}

Set-Location (Join-Path $PSScriptRoot "..")
Write-Host "Starting backend on port $Port (OTP also written to dev-otp.log)..."
npm run dev
