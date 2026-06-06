# Fix corrupted Android SDK Platform 35 install
# Run in PowerShell, then retry: flutter run

$sdk = "$env:LOCALAPPDATA\Android\Sdk"
$proxy = "http://172.16.52.2:8080"

Write-Host "Cleaning SDK temp and broken android-35..."
Remove-Item "$sdk\.temp" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "$sdk\platforms\android-35" -Recurse -Force -ErrorAction SilentlyContinue

$zip = "$env:TEMP\platform-35_r02.zip"
Write-Host "Downloading Android SDK Platform 35 (revision 2) via proxy..."
curl.exe -x $proxy -L -o $zip "https://dl.google.com/android/repository/platform-35_r02.zip"

if (-not (Test-Path $zip)) {
    Write-Error "Download failed. Install via Android Studio: SDK Manager -> Android 15.0 (API 35)."
    exit 1
}

$staging = "$env:TEMP\android-35-staging"
Remove-Item $staging -Recurse -Force -ErrorAction SilentlyContinue
Expand-Archive -Path $zip -DestinationPath $staging -Force

$inner = Get-ChildItem $staging -Directory | Select-Object -First 1
if ($inner.Name -eq "android-35") {
    Move-Item $inner.FullName "$sdk\platforms\android-35"
} else {
    Move-Item $staging "$sdk\platforms\android-35"
}

if (Test-Path "$sdk\platforms\android-35\android.jar") {
    Write-Host "SUCCESS: android-35 installed."
} else {
    Write-Host "Install incomplete. Use Android Studio SDK Manager -> Android 15.0 (API 35)."
}
