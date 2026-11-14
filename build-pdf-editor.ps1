$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$project = Join-Path $root 'pdf_editor'
$build = Join-Path $project 'dist\pdf-master-web\browser'
$destination = Join-Path $root 'RpgTable.Api\wwwroot\pdf-editor'

if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    throw 'Para reconstruir o editor PDF, instale Node.js 22.12+ e adicione node/npm ao PATH.'
}
if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
    throw 'npm não foi encontrado. Reinstale o Node.js 22.12+ com npm.'
}

Push-Location $project
try {
    if (-not (Test-Path (Join-Path $project 'node_modules'))) {
        npm ci --ignore-scripts
        if ($LASTEXITCODE -ne 0) { throw 'Não foi possível instalar as dependências do editor PDF.' }
    }

    npm run build
    if ($LASTEXITCODE -ne 0) { throw 'A compilação do editor PDF falhou.' }
} finally {
    Pop-Location
}

if (-not (Test-Path (Join-Path $build 'index.html'))) {
    throw 'O build do editor não gerou o arquivo index.html esperado.'
}

New-Item -ItemType Directory -Path $destination -Force | Out-Null
Get-ChildItem -Path $destination -File -Filter 'main-*.js' | Remove-Item -Force
Get-ChildItem -Path $destination -File -Filter 'styles-*.css' | Remove-Item -Force
$oldRedirect = Join-Path $destination '_redirects'
if (Test-Path $oldRedirect) { Remove-Item -LiteralPath $oldRedirect -Force }
Copy-Item -Path (Join-Path $build '*') -Destination $destination -Recurse -Force
Write-Host "Editor PDF publicado em $destination"
