# FaithLink / local helper: run Grok CLI through corporate proxy
# Usage: .\scripts\grok-with-proxy.ps1 login --device-auth
#        .\scripts\grok-with-proxy.ps1

$ProxyUrl = "http://172.16.52.2:8080"

$env:HTTP_PROXY  = $ProxyUrl
$env:HTTPS_PROXY = $ProxyUrl
$env:ALL_PROXY   = $ProxyUrl
$env:NO_PROXY    = "localhost,127.0.0.1"

$GrokBin = Join-Path $env:USERPROFILE ".grok\bin\grok.exe"
if (-not (Test-Path $GrokBin)) {
    Write-Error "grok.exe not found at $GrokBin. Install Grok CLI first."
    exit 1
}

if ($args.Count -eq 0) {
    & $GrokBin
} else {
    & $GrokBin @args
}
