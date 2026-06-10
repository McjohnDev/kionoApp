# Run Flutter on Android emulator (no proxy).
# Usage: .\scripts\flutter-run-emulator.ps1

Remove-Item Env:HTTP_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:HTTPS_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:ALL_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:NO_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:SOCKS_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:JAVA_TOOL_OPTIONS -ErrorAction SilentlyContinue

$env:Path = "D:\SDK\flutter\bin;$env:Path"

Push-Location (Join-Path $PSScriptRoot "..\flutter_app" | Resolve-Path)
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:4000 @args
Pop-Location
