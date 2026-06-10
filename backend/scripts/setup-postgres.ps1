# Create KoinoApp PostgreSQL database and apply migrations.
#
# Usage:
#   .\scripts\setup-postgres.ps1
#   .\scripts\setup-postgres.ps1 -Password "your-postgres-password"
#   .\scripts\setup-postgres.ps1 -Database koino -User postgres -Port 5432

param(
    [string]$User = "postgres",
    [string]$Password = "",
    [string]$DbHost = "localhost",
    [int]$Port = 5432,
    [string]$Database = "koino"
)

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

$psqlCandidates = @(
    "C:\Program Files\PostgreSQL\18\bin\psql.exe",
    "C:\Program Files\PostgreSQL\17\bin\psql.exe",
    "C:\Program Files\PostgreSQL\16\bin\psql.exe"
)
$psql = $psqlCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $psql) {
    $cmd = Get-Command psql -ErrorAction SilentlyContinue
    if ($cmd) { $psql = $cmd.Source }
}
if (-not $psql) {
    Write-Error "psql not found. Install PostgreSQL and retry."
}

if (-not $Password) {
    $Password = Read-Host "PostgreSQL password for user '$User'" -AsSecureString
    $Password = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)
    )
}

$env:PGPASSWORD = $Password
$adminUrl = "postgresql://${User}:${Password}@${DbHost}:${Port}/postgres"

Write-Host "Checking PostgreSQL connection..."
& $psql -U $User -h $DbHost -p $Port -d postgres -c "SELECT version();" | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Error "Cannot connect as $User. Check password and that PostgreSQL service is running."
}

Write-Host "Creating database '$Database' (if missing)..."
$exists = & $psql -U $User -h $DbHost -p $Port -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = '$Database';"
if ($exists -match "1") {
    Write-Host "  Database '$Database' already exists."
} else {
    & $psql -U $User -h $DbHost -p $Port -d postgres -c "CREATE DATABASE $Database;"
    if ($LASTEXITCODE -ne 0) { Write-Error "CREATE DATABASE failed." }
    Write-Host "  Created database '$Database'."
}

$databaseUrl = "postgresql://${User}:${Password}@${DbHost}:${Port}/${Database}"
$env:DATABASE_URL = $databaseUrl

$envFile = Join-Path $root ".env"
if (Test-Path $envFile) {
    $content = Get-Content $envFile -Raw
    if ($content -match '(?m)^DATABASE_URL=') {
        $content = $content -replace '(?m)^DATABASE_URL=.*$', "DATABASE_URL=$databaseUrl"
    } else {
        $content += "`nDATABASE_URL=$databaseUrl`n"
    }
    Set-Content -Path $envFile -Value $content.TrimEnd() -NoNewline
    Add-Content -Path $envFile -Value ""
    Write-Host "Updated $envFile with DATABASE_URL."
} else {
    Copy-Item (Join-Path $root ".env.example") $envFile
    (Get-Content $envFile) -replace '(?m)^DATABASE_URL=.*$', "DATABASE_URL=$databaseUrl" | Set-Content $envFile
    Write-Host "Created $envFile from .env.example."
}

Write-Host "Running migrations..."
npm run migrate
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ""
Write-Host "Done. Start backend: npm run dev"
Write-Host "  Auth store should log: postgres"
