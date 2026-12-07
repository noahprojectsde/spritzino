# Hinterlegt den lokalen Release-Signaturschlüssel als GitHub-Secrets für den
# Workflow "Release APK" und startet danach einen ersten Cloud-Build.
# Aufruf: powershell -ExecutionPolicy Bypass -File <Projektordner>\tool\setup-signing-secrets.ps1
# 'Continue': in PowerShell 5.1 würde 'Stop' jede gh-Meldung auf stderr als Abbruch werten.
# Fehler fängt Invoke-Gh über den Exit-Code ab.
$ErrorActionPreference = 'Continue'
$gh = 'C:\Program Files\GitHub CLI\gh.exe'
$repo = 'noahprojectsde/spritzino'
$keystore = Join-Path $env:USERPROFILE 'spritzino-release.jks'
$props = Join-Path $PSScriptRoot '..\android\key.properties'

function Invoke-Gh {
  & $gh @args
  if ($LASTEXITCODE -ne 0) { throw "gh $($args[0..1] -join ' ') ist fehlgeschlagen (Exit $LASTEXITCODE)." }
}

if (-not (Test-Path $keystore)) { throw "Keystore fehlt: $keystore" }
if (-not (Test-Path $props)) { throw "key.properties fehlt: $props" }

# Bei GitHub angemeldet? Sonst jetzt anmelden.
$null = cmd /c "`"$gh`" auth status >nul 2>&1"
if ($LASTEXITCODE -ne 0) {
  Write-Host 'Bei GitHub anmelden (Browser öffnet sich, Code eingeben):' -ForegroundColor Yellow
  Invoke-Gh auth login --hostname github.com --git-protocol https --web --scopes 'repo,workflow'
}

$kv = @{}
Get-Content $props | ForEach-Object { if ($_ -match '^([^=]+)=(.*)$') { $kv[$Matches[1]] = $Matches[2] } }

Invoke-Gh secret set KEYSTORE_BASE64 --repo $repo --body ([Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore)))
Invoke-Gh secret set KEYSTORE_PASSWORD --repo $repo --body $kv['storePassword']
Invoke-Gh secret set KEY_PASSWORD --repo $repo --body $kv['keyPassword']
Invoke-Gh secret set KEY_ALIAS --repo $repo --body $kv['keyAlias']
Invoke-Gh secret list --repo $repo

Invoke-Gh workflow run release-apk.yml --repo $repo --ref main
Write-Host "`nBuild gestartet: https://github.com/$repo/actions" -ForegroundColor Green
