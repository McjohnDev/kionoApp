# Tail backend dev logs in one window.
$root = Join-Path $PSScriptRoot ".."
Set-Location $root
@("dev-api.log", "dev-otp.log") | ForEach-Object {
    if (-not (Test-Path $_)) { New-Item -ItemType File -Path $_ -Force | Out-Null }
}
Write-Host "Watching dev-api.log, dev-otp.log"
Write-Host "Press Ctrl+C to stop.`n"
Get-Content -Path "dev-api.log", "dev-otp.log" -Wait -Tail 30
