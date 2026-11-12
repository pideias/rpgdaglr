$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$api = Join-Path $root 'RpgTable.Api'
$app = Join-Path $root 'rpg_table_app'

Set-Location $app
flutter build web
if ($LASTEXITCODE -ne 0) { throw 'A compilação do aplicativo Flutter falhou.' }

Start-Process dotnet -ArgumentList @('run', '--project', (Join-Path $api 'RpgTable.Api.csproj'), '--urls', 'http://localhost:5080') -WorkingDirectory $api

$ready = $false
for ($attempt = 0; $attempt -lt 30; $attempt++) {
    try {
        Invoke-RestMethod 'http://localhost:5080/health' -TimeoutSec 2 | Out-Null
        $ready = $true
        break
    } catch {
        Start-Sleep -Seconds 1
    }
}
if (-not $ready) { throw 'A API local não iniciou. Confira a janela do servidor.' }

Write-Host 'Aplicativo: http://localhost:5080'
Write-Host 'API:       http://localhost:5080/api/session/demo'
Start-Process 'http://localhost:5080'
