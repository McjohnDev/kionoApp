# Discover Android phones and emulators (local AVD, remote adb, Firebase Test Lab streams).
# Dot-source: . (Join-Path $PSScriptRoot "discover-android-devices.ps1")
# Sets: $AndroidEmulators, $AndroidPhones (arrays of [PSCustomObject] Id, Name, Kind)

function Test-IsQemuEmulator([string]$AdbExe, [string]$Serial) {
    if ($Serial -match '^emulator-') { return $true }
    try {
        $qemu = & $AdbExe -s $Serial shell getprop ro.kernel.qemu 2>$null
        if ($qemu -match '1') { return $true }
        $model = & $AdbExe -s $Serial shell getprop ro.product.model 2>$null
        if ($model -match 'sdk_gphone|Android SDK built for|Emulator') { return $true }
    } catch {}
    return $false
}

function Get-DiscoveredAndroidDevices([string]$AdbExe) {
    $byId = @{}

    try {
        $json = flutter devices --machine 2>$null
        if ($json) {
            foreach ($d in ($json | ConvertFrom-Json)) {
                if ($d.targetPlatform -notlike "android*") { continue }
                $id = [string]$d.id
                if ([string]::IsNullOrWhiteSpace($id)) { continue }
                $isEmu = [bool]$d.emulator
                if (-not $isEmu -and $AdbExe) {
                    $isEmu = Test-IsQemuEmulator -AdbExe $AdbExe -Serial $id
                }
                $byId[$id] = [PSCustomObject]@{
                    Id       = $id
                    Name     = [string]$d.name
                    IsEmulator = $isEmu
                    Source   = "flutter"
                }
            }
        }
    } catch {
        Write-Warning "flutter devices --machine failed: $_"
    }

    if ($AdbExe -and (Test-Path $AdbExe)) {
        $lines = & $AdbExe devices -l 2>&1
        foreach ($line in $lines) {
            if ($line -match '^\s*(\S+)\s+device\b') {
                $id = $Matches[1]
                if ($id -eq "List") { continue }
                $isEmu = Test-IsQemuEmulator -AdbExe $AdbExe -Serial $id
                if ($byId.ContainsKey($id)) {
                    if ($isEmu) { $byId[$id].IsEmulator = $true }
                } else {
                    $name = $id
                    if ($line -match 'model:(\S+)') { $name = $Matches[1] -replace '_', ' ' }
                    $byId[$id] = [PSCustomObject]@{
                        Id         = $id
                        Name       = $name
                        IsEmulator = $isEmu
                        Source     = "adb"
                    }
                }
            }
        }
    }

    # Network adb (remote / Firebase Test Lab): treat as emulator when qemu or emulator-* id
    foreach ($entry in @($byId.Values)) {
        if ($entry.Id -match ':\d+$' -and -not $entry.IsEmulator -and $AdbExe) {
            if (Test-IsQemuEmulator -AdbExe $AdbExe -Serial $entry.Id) {
                $entry.IsEmulator = $true
            }
        }
    }

    return @($byId.Values)
}

$AndroidEmulators = @()
$AndroidPhones = @()

if (-not $adb) {
    $adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
    if (-not (Test-Path $adb)) { $adb = "$env:ANDROID_HOME\platform-tools\adb.exe" }
    if (-not (Test-Path $adb)) { $adb = "$env:ANDROID_SDK_ROOT\platform-tools\adb.exe" }
}

$all = Get-DiscoveredAndroidDevices -AdbExe $adb
$AndroidEmulators = @($all | Where-Object { $_.IsEmulator })
$AndroidPhones = @($all | Where-Object { -not $_.IsEmulator })
