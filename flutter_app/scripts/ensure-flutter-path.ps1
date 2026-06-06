# Ensure flutter/flutter.bat is on PATH for this PowerShell session.
if (Get-Command flutter -ErrorAction SilentlyContinue) {
    return
}

$candidates = @(
    "$env:FLUTTER_ROOT\bin",
    "D:\SDK\flutter\bin",
    "$env:LOCALAPPDATA\flutter\bin",
    "$env:USERPROFILE\flutter\bin",
    "$env:USERPROFILE\develop\flutter\bin"
)

foreach ($dir in $candidates) {
    if (-not $dir) { continue }
    $bat = Join-Path $dir "flutter.bat"
    if (Test-Path $bat) {
        $env:Path = "$dir;$env:Path"
        Write-Host "Using Flutter: $bat"
        return
    }
}

Write-Error @"
flutter not found on PATH.

Add Flutter to PATH, or set for this session:
  `$env:Path = "D:\SDK\flutter\bin;" + `$env:Path

Then rerun the script.
"@
