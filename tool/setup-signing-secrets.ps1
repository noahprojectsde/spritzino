# Hinterlegt den lokalen Release-Signaturschlüssel als GitHub-Secrets für den
# Workflow "Release APK" und startet danach einen ersten Cloud-Build.
# Aufruf aus dem Projektordner:  powershell -ExecutionPolicy Bypass -File tool\setup-signing-secrets.ps1
$ErrorActionPreference = 'Stop'
$gh = 'C:\Program Files\GitHub CLI\gh.exe'
$keystore = Join-Path $env:USERPROFILE 'spritzino-release.jks'
$props = Join-Path $PSScriptRoot '..\android\key.properties'

if (-not (Test-Path $keystore)) { throw "Keystore fehlt: $keystore" }
$kv = @{}
Get-Content $props | ForEach-Object { if ($_ -match '^([^=]+)=(.*)$') { $kv[$Matches[1]] = $Matches[2] } }

& $gh secret set KEYSTORE_BASE64 --body ([Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore)))
& $gh secret set KEYSTORE_PASSWORD --body $kv['storePassword']
& $gh secret set KEY_PASSWORD --body $kv['keyPassword']
& $gh secret set KEY_ALIAS --body $kv['keyAlias']
& $gh secret list

& $gh workflow run release-apk.yml --ref main
Write-Host "`nBuild gestartet: https://github.com/noahprojectsde/spritzino/actions" -ForegroundColor Green
