# Single backend on port 4000 with visible logs (OTP, posts, auth, etc.).
# Logs: console + dev-api.log + dev-otp.log
param([int]$Port = 4000)

$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
$root = Join-Path $PSScriptRoot ".."
Set-Location $root

Write-Host "Stopping anything on port $Port..."
$lines = netstat -ano | Select-String "LISTENING" | Select-String ":$Port\s"
if ($lines) {
    $procIds = $lines | ForEach-Object { ($_ -split '\s+')[-1] } | Select-Object -Unique
    foreach ($procId in $procIds) {
        if ($procId -match '^\d+$' -and [int]$procId -gt 0) {
            Write-Host "Stopping PID $procId on port $Port..."
            taskkill /PID $procId /F 2>$null
        }
    }
    Start-Sleep -Seconds 1
}

Write-Host ""
Write-Host "Dev log files (tail in another terminal: .\scripts\watch-dev-logs.ps1):"
Write-Host "  $root\dev-api.log   — all HTTP requests"
Write-Host "  $root\dev-otp.log   — OTP codes"
Write-Host ""
npm run dev
