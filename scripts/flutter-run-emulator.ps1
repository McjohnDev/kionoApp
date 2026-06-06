# Run Flutter on Android emulator with proxy for pub/gradle but NOT for VM Service (localhost)
# Usage: .\scripts\flutter-run-emulator.ps1

$ProxyUrl = "http://172.16.52.2:8080"

$env:HTTP_PROXY  = $ProxyUrl
$env:HTTPS_PROXY = $ProxyUrl
$env:NO_PROXY    = "localhost,127.0.0.1,10.0.2.2,<local>,*.local"
$env:no_proxy    = $env:NO_PROXY

Remove-Item Env:SOCKS_PROXY -ErrorAction SilentlyContinue
$env:JAVA_TOOL_OPTIONS = "-Dhttp.proxyHost=172.16.52.2 -Dhttp.proxyPort=8080 -Dhttps.proxyHost=172.16.52.2 -Dhttps.proxyPort=8080 -Dhttp.nonProxyHosts=localhost|127.0.0.1|10.0.2.2"

$env:Path = "D:\SDK\flutter\bin;$env:Path"

Push-Location (Join-Path $PSScriptRoot "..\flutter_app" | Resolve-Path)
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:4000 @args
Pop-Location
