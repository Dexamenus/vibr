[CmdletBinding()]
param(
    [string]$ApiBaseUrl = 'https://43.133.43.233.nip.io/api',
    [string]$GoogleWebClientId = '877348312793-8lkq29sntl28l0r19t1g9oc88i117amk.apps.googleusercontent.com',
    [int]$WebPort = 5000,
    [string[]]$FlutterArgs = @()
)

$ErrorActionPreference = 'Stop'

Write-Host "Flutter web → VIBR backend" -ForegroundColor Cyan
Write-Host "  API_BASE_URL         = $ApiBaseUrl"
Write-Host "  GOOGLE_WEB_CLIENT_ID = $GoogleWebClientId"
Write-Host "  Web port             = $WebPort"
Write-Host ""

$appRoot = Split-Path -Parent $PSCommandPath
Push-Location $appRoot
try {
    & flutter run `
        -d chrome `
        --web-port=$WebPort `
        "--dart-define=API_BASE_URL=$ApiBaseUrl" `
        "--dart-define=GOOGLE_WEB_CLIENT_ID=$GoogleWebClientId" `
        @FlutterArgs

    if ($LASTEXITCODE -ne 0) {
        throw "flutter run failed with exit code $LASTEXITCODE."
    }
}
finally {
    Pop-Location
}
