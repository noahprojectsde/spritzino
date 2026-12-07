# Schreibt die vier Signatur-Secrets in eine Textdatei im Benutzerordner und öffnet
# die GitHub-Seite zum Eintragen. Alternative zu setup-signing-secrets.ps1, wenn
# die GitHub-CLI-Anmeldung nicht klappt. Datei danach unbedingt löschen!
# Aufruf: powershell -ExecutionPolicy Bypass -File <Projektordner>\tool\export-signing-secrets.ps1
$ErrorActionPreference = 'Stop'
$keystore = Join-Path $env:USERPROFILE 'spritzino-release.jks'
$props = Join-Path $PSScriptRoot '..\android\key.properties'
$out = Join-Path $env:USERPROFILE 'spritzino-secrets-LOESCHEN.txt'

$kv = @{}
Get-Content $props | ForEach-Object { if ($_ -match '^([^=]+)=(.*)$') { $kv[$Matches[1]] = $Matches[2] } }

@"
Auf https://github.com/noahprojectsde/spritzino/settings/secrets/actions
viermal "New repository secret" klicken und jeweils Name + Wert eintragen.
Danach DIESE DATEI LÖSCHEN.

Name: KEY_ALIAS
$($kv['keyAlias'])

Name: KEYSTORE_PASSWORD
$($kv['storePassword'])

Name: KEY_PASSWORD
$($kv['keyPassword'])

Name: KEYSTORE_BASE64   (eine sehr lange Zeile, komplett kopieren)
$([Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore)))
"@ | Set-Content -Path $out -Encoding UTF8

Start-Process notepad.exe $out
Start-Process 'https://github.com/noahprojectsde/spritzino/settings/secrets/actions'
Write-Host "Werte stehen in $out - nach dem Eintragen löschen!" -ForegroundColor Yellow
