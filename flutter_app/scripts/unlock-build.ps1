# Stop parallel Flutter builds and clear stale .filecache / temp dill locks.
# Run this BEFORE any build if you see ".filecache" or "app.dill.incremental.dill" errors.
#
# IMPORTANT: Press 'q' in ALL flutter run / flutter attach terminals first,
# or use -ForceKillFlutter to stop dart/java (kills every Flutter project on this PC).

param([switch]$ForceKillFlutter)

$ErrorActionPreference = "SilentlyContinue"
Set-Location (Join-Path $PSScriptRoot "..")
$root = Get-Location

Write-Host "== Unlock Flutter build ($root) =="

$running = @()
Get-Process dart, java -ErrorAction SilentlyContinue | ForEach-Object { $running += $_ }
if ($running.Count -gt 0) {
    Write-Host "Found $($running.Count) dart/java process(es):"
    $running | ForEach-Object { Write-Host "  PID $($_.Id) $($_.ProcessName)" }
    if ($ForceKillFlutter) {
        Write-Host "Stopping dart/java..."
        $running | Stop-Process -Force
        Start-Sleep -Seconds 2
    } else {
        Write-Host ""
        Write-Host "Stop them manually (q in flutter terminals) OR re-run with -ForceKillFlutter"
        Write-Host ""
    }
}

Write-Host "Stopping Gradle daemons..."
Push-Location android
& .\gradlew.bat --stop 2>$null
Pop-Location

Write-Host "Removing .dart_tool\flutter_build and build\..."
for ($i = 0; $i -lt 3; $i++) {
    Remove-Item -Recurse -Force ".dart_tool\flutter_build" -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force "build" -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500
}

Write-Host "Clearing stale Flutter temp (flutter_tools.*)..."
$temp = [System.IO.Path]::GetTempPath()
Get-ChildItem -Path $temp -Filter "flutter_tools.*" -Directory -ErrorAction SilentlyContinue |
    Remove-Recurse -Force -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "OK. Rules to avoid .filecache errors:"
Write-Host '  - Only ONE Android build at a time (no parallel flutter run + build apk).'
Write-Host '  - Phone: flutter run OR flutter attach - not both, not while building emulator APK.'
Write-Host '  - Chrome (web) can run in a separate terminal AFTER emulator APK is built.'
Write-Host ""
Write-Host 'Next: .\scripts\build-install-emulator.ps1   OR   flutter run -d DEVICE_ID'
