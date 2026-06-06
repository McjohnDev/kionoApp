# Add Windows Defender exclusions for Flutter/Gradle builds
# Run PowerShell AS ADMINISTRATOR, then:
#   Set-ExecutionPolicy -Scope Process Bypass
#   D:\SChrist\scripts\add-defender-exclusions.ps1

$paths = @(
    "D:\SChrist",
    "D:\SDK\flutter",
    "C:\Users\jkoum\.gradle",
    "C:\Users\jkoum\AppData\Local\Android\Sdk"
)

foreach ($path in $paths) {
    if (Test-Path $path) {
        try {
            Add-MpPreference -ExclusionPath $path -ErrorAction Stop
            Write-Host "Excluded: $path" -ForegroundColor Green
        } catch {
            Write-Host "Failed: $path - $($_.Exception.Message)" -ForegroundColor Yellow
        }
    } else {
        Write-Host "Skip (not found): $path" -ForegroundColor DarkGray
    }
}

Write-Host ""
Write-Host "Optional: also exclude process names (if locks persist):"
Write-Host "  Add-MpPreference -ExclusionProcess 'java.exe','gradle.exe','dart.exe'"
Write-Host ""
Write-Host "Then run: D:\SChrist\scripts\fix-gradle-locks.ps1"
Write-Host "Then: flutter pub get && flutter run ..."
