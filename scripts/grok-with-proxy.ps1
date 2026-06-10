# Run Grok CLI (no proxy).
# Usage: .\scripts\grok-with-proxy.ps1 login --device-auth
#        .\scripts\grok-with-proxy.ps1

Remove-Item Env:HTTP_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:HTTPS_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:ALL_PROXY -ErrorAction SilentlyContinue
Remove-Item Env:NO_PROXY -ErrorAction SilentlyContinue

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
