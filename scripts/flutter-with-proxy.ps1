# Run Flutter/Dart commands (no proxy).
# Usage: .\scripts\flutter-with-proxy.ps1 pub get
#        .\scripts\flutter-with-proxy.ps1 run

Remove-Item Env:HTTP_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:HTTPS_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:ALL_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:NO_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:SOCKS_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:JAVA_TOOL_OPTIONS -ErrorAction SilentlyContinue

$env:Path = "D:\SDK\flutter\bin;$env:Path"

if ($args.Count -eq 0) {
    flutter --version
} else {
    flutter @args
}
