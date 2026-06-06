# Run Flutter/Dart commands through corporate proxy
# Usage: .\scripts\flutter-with-proxy.ps1 pub get
#        .\scripts\flutter-with-proxy.ps1 run

$ProxyUrl = "http://172.16.52.2:8080"

$env:HTTP_PROXY  = $ProxyUrl
$env:HTTPS_PROXY = $ProxyUrl
$env:ALL_PROXY   = $ProxyUrl
# Keep localhost/emulator traffic OFF the corporate proxy (fixes VM Service WebSocket 403)
$env:NO_PROXY    = "localhost,127.0.0.1,10.0.2.2,<local>,*.local"
$env:no_proxy    = $env:NO_PROXY

# Avoid broken SOCKS settings breaking Java/Gradle (use HTTP proxy only)
Remove-Item Env:SOCKS_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:ALL_PROXY -ErrorAction SilentlyContinue
$env:ALL_PROXY = $ProxyUrl

# Gradle/JVM proxy for Android builds
$env:JAVA_TOOL_OPTIONS = "-Dhttp.proxyHost=172.16.52.2 -Dhttp.proxyPort=8080 -Dhttps.proxyHost=172.16.52.2 -Dhttps.proxyPort=8080"

$env:Path = "D:\SDK\flutter\bin;$env:Path"

if ($args.Count -eq 0) {
    flutter --version
} else {
    flutter @args
}
