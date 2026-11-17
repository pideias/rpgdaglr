$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$api = Join-Path $root 'RpgTable.Api'
$app = Join-Path $root 'rpg_table_app'

Set-Location $app
flutter build web
if ($LASTEXITCODE -ne 0) { throw 'A compilação do aplicativo Flutter falhou.' }

$project = Join-Path $api 'RpgTable.Api.csproj'
$ready = $false
try {
    Invoke-RestMethod 'http://localhost:5080/health' -TimeoutSec 2 | Out-Null
    $ready = $true
} catch { }

if (-not $ready) {
    Start-Process dotnet -ArgumentList @('run', '--project', "`"$project`"", '--urls', 'http://0.0.0.0:5080') -WorkingDirectory $api
}

for ($attempt = 0; -not $ready -and $attempt -lt 60; $attempt++) {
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
Write-Host 'Outros dispositivos na mesma rede: use http://<IP deste computador>:5080'

$braveCandidates = @(
    "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
    "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe",
    "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe"
)
$braveCommand = Get-Command brave.exe -ErrorAction SilentlyContinue
$bravePath = if ($braveCommand) { $braveCommand.Source } else { $braveCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1 }
if (-not $bravePath) { throw 'O Brave não foi encontrado. Instale o Brave para abrir o aplicativo.' }
Start-Process -FilePath $bravePath -ArgumentList 'http://localhost:5080'
