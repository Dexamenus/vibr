# Membuat file rilis (AAB) untuk Play Store. Butuh android/key.properties.
[CmdletBinding()]
param(
    [string]$ApiBaseUrl = 'https://vibr.my.id/api',
    [string]$GoogleWebClientId = '877348312793-8lkq29sntl28l0r19t1g9oc88i117amk.apps.googleusercontent.com'
)

$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    if (-not (Test-Path 'android/key.properties')) {
        throw 'android/key.properties belum ada. Salin dari key.properties.example lalu isi.'
    }
    & flutter build appbundle --release `
        "--dart-define=API_BASE_URL=$ApiBaseUrl" `
        "--dart-define=GOOGLE_WEB_CLIENT_ID=$GoogleWebClientId"
    if ($LASTEXITCODE -ne 0) { throw "Build gagal (kode $LASTEXITCODE)." }
    Write-Host 'Selesai: build/app/outputs/bundle/release/app-release.aab' -ForegroundColor Green
}
finally {
    Pop-Location
}
