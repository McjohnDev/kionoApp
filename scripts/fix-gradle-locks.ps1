# Fix Gradle "Accès refusé" / lock errors on Windows
# Common cause: antivirus locking build/gradle files during compile.
# First run (as Admin): D:\SChrist\scripts\add-defender-exclusions.ps1
# Close other flutter/gradle terminals before running this script.

Write-Host "Stopping Gradle daemons..."
$androidDir = Join-Path $PSScriptRoot "..\flutter_app\android" | Resolve-Path
Push-Location $androidDir
if (Test-Path ".\gradlew.bat") {
    .\gradlew.bat --stop 2>$null
}
Pop-Location

Write-Host "Stopping Java processes (Gradle)..."
Get-Process -Name java -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

Write-Host "Cleaning Flutter/Gradle caches..."
$flutterApp = Join-Path $PSScriptRoot "..\flutter_app" | Resolve-Path
Remove-Item "$flutterApp\build" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$flutterApp\android\.gradle" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$flutterApp\android\.kotlin" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$env:USERPROFILE\.gradle\daemon\9.1.0" -Recurse -Force -ErrorAction SilentlyContinue

$env:Path = "D:\SDK\flutter\bin;$env:Path"
Push-Location $flutterApp
flutter clean
Pop-Location

Write-Host "Done. Run flutter again in a single terminal."
