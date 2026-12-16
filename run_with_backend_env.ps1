[CmdletBinding()]
param(
    [string]$BackendEnvPath,
    # Pilihan umum ApiBaseUrl:
    # - HP Fisik (USB) + npm run start:dev : 'http://127.0.0.1:3000/api'
    # - HP Fisik (USB) + Docker            : 'http://127.0.0.1/api'
    # - Emulator + npm run start:dev       : 'http://10.0.2.2:3000/api'
    # - Emulator + Docker                  : 'http://10.0.2.2/api'
    [string]$ApiBaseUrl = 'http://127.0.0.1:3000/api',
    [string[]]$FlutterArgs = @()
)

$ErrorActionPreference = 'Stop'

$appRoot = Split-Path -Parent $PSCommandPath
if ([string]::IsNullOrWhiteSpace($BackendEnvPath)) {
    $BackendEnvPath = Join-Path $appRoot '..\Capstone-Framework\.env'
}

if (-not (Test-Path -LiteralPath $BackendEnvPath)) {
    throw "Backend .env file not found at: $BackendEnvPath"
}

$clientIdEntry = Select-String `
    -LiteralPath $BackendEnvPath `
    -Pattern '^\s*GOOGLE_CLIENT_ID\s*=' |
    Select-Object -First 1

if ($null -eq $clientIdEntry) {
    throw 'GOOGLE_CLIENT_ID is missing from the backend .env file.'
}

$googleWebClientId = ($clientIdEntry.Line -split '=', 2)[1].Trim()
if (
    $googleWebClientId.Length -ge 2 -and
    (($googleWebClientId.StartsWith('"') -and $googleWebClientId.EndsWith('"')) -or
        ($googleWebClientId.StartsWith("'") -and $googleWebClientId.EndsWith("'")))
) {
    $googleWebClientId = $googleWebClientId.Substring(
        1,
        $googleWebClientId.Length - 2
    )
}

if ($googleWebClientId -notmatch '^[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$') {
    throw 'GOOGLE_CLIENT_ID is empty or is not a configured Google Web client ID.'
}

# Otomatis jalankan adb reverse jika memakai 127.0.0.1 / localhost (untuk HP fisik via USB)
$uri = [uri]$ApiBaseUrl
if ($uri.Host -in @('127.0.0.1', 'localhost')) {
    $adbExe = (Get-Command adb -ErrorAction SilentlyContinue).Source
    if ([string]::IsNullOrWhiteSpace($adbExe)) {
        $candidates = @(
            "$env:ANDROID_HOME\platform-tools\adb.exe",
            "$env:ANDROID_SDK_ROOT\platform-tools\adb.exe",
            'D:\sdkAndroidStudio\platform-tools\adb.exe'
        )
        $adbExe = $candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    }

    if ($adbExe) {
        $port = $uri.Port
        Write-Host "Menjalankan adb reverse tcp:$port tcp:$port ..." -ForegroundColor Cyan
        $prevPref = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        & $adbExe reverse "tcp:$port" "tcp:$port" 2>&1 | Out-Null
        $adbExit = $LASTEXITCODE
        $ErrorActionPreference = $prevPref

        if ($adbExit -ne 0) {
            Write-Warning "adb reverse gagal (pastikan HP terhubung via USB dan USB Debugging aktif)."
        }
    }
}

Write-Host "Menjalankan Flutter dengan API_BASE_URL = $ApiBaseUrl" -ForegroundColor Green

Push-Location $appRoot
try {
    & flutter run `
        "--dart-define=GOOGLE_WEB_CLIENT_ID=$googleWebClientId" `
        "--dart-define=API_BASE_URL=$ApiBaseUrl" `
        @FlutterArgs

    if ($LASTEXITCODE -ne 0) {
        throw "flutter run failed with exit code $LASTEXITCODE."
    }
}
finally {
    Pop-Location
}