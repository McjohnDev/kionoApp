# Add Flutter + adb to PATH for this PowerShell session.
. (Join-Path $PSScriptRoot "ensure-flutter-path.ps1")

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    $adbDirs = @(
        "$env:LOCALAPPDATA\Android\Sdk\platform-tools",
        "$env:ANDROID_HOME\platform-tools",
        "$env:ANDROID_SDK_ROOT\platform-tools"
    )
    foreach ($dir in $adbDirs) {
        if ($dir -and (Test-Path (Join-Path $dir "adb.exe"))) {
            $env:Path = "$dir;$env:Path"
            Write-Host "Using adb: $(Join-Path $dir 'adb.exe')"
            break
        }
    }
}

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Write-Warning "adb not on PATH. Use full path:"
    Write-Host '  & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices'
}
