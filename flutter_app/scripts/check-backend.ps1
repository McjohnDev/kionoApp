# Verify KoinoApp backend on localhost (bypasses corporate HTTP proxy).
param([int]$Port = 4000)

$env:NO_PROXY = "localhost,127.0.0.1,::1,10.0.2.2,$env:NO_PROXY"
$url = "http://127.0.0.1:$Port/health"

try {
    $r = Invoke-WebRequest -Uri $url -UseBasicParsing -Proxy $null -TimeoutSec 5
    Write-Host "OK $url"
    Write-Host $r.Content
    exit 0
} catch {
    Write-Host "FAIL $url — $($_.Exception.Message)"
    Write-Host ""
    Write-Host "If port 4000 is in use but health fails, another process may own the port."
    Write-Host "Start backend: cd D:\SChrist\backend && npm run dev"
    exit 1
}
