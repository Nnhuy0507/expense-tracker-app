$ErrorActionPreference = "Stop"

$keyFile = Join-Path $PSScriptRoot "api_keys.json"
if (-not (Test-Path $keyFile)) {
    Write-Host "Chua co api_keys.json. Hay copy api_keys.json.example thanh api_keys.json va dien key." -ForegroundColor Red
    exit 1
}

flutter run -d chrome --dart-define-from-file=$keyFile
