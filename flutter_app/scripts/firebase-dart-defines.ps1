# Shared --dart-define flags for Firebase / FCM (Phase 8).
# Dot-source from run/build scripts: . (Join-Path $PSScriptRoot "firebase-dart-defines.ps1")

$FlutterFirebaseDartDefines = @("--dart-define=FIREBASE_ENABLED=true")

$googleServices = Join-Path $PSScriptRoot "..\android\app\google-services.json"
if (-not (Test-Path $googleServices)) {
    Write-Warning "google-services.json not found — Firebase push disabled for this run."
    Write-Host "  Run: dart pub global activate flutterfire_cli && flutterfire configure --project=koino-21361" -ForegroundColor DarkGray
    $FlutterFirebaseDartDefines = @("--dart-define=FIREBASE_ENABLED=false")
} else {
    try {
        $gs = Get-Content $googleServices -Raw | ConvertFrom-Json
        $projectId = $gs.project_info.project_id
        if ($projectId -match 'placeholder' -or [string]::IsNullOrWhiteSpace($projectId)) {
            Write-Warning "Placeholder google-services.json — Firebase push disabled."
            $FlutterFirebaseDartDefines = @("--dart-define=FIREBASE_ENABLED=false")
        } else {
            Write-Host "Firebase: enabled (project $projectId)" -ForegroundColor DarkGreen
        }
    } catch {
        Write-Warning "Could not read google-services.json — Firebase push disabled."
        $FlutterFirebaseDartDefines = @("--dart-define=FIREBASE_ENABLED=false")
    }
}
