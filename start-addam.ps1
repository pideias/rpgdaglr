$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$service = Join-Path $root 'AddamPython'
$model = if ($env:ADDAM_MODEL) { $env:ADDAM_MODEL } else { 'qwen2.5:0.5b' }

function Find-Python {
    $candidates = @(
        "$env:LOCALAPPDATA\Programs\Python\Python313\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python311\python.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python310\python.exe",
        "$env:ProgramFiles\Python313\python.exe",
        "$env:ProgramFiles\Python312\python.exe",
        "$env:ProgramFiles\Python311\python.exe",
        "$env:ProgramFiles\Python310\python.exe"
    )
    foreach ($candidate in $candidates) {
        if (Test-Path $candidate) { return $candidate }
    }
    $command = Get-Command python -ErrorAction SilentlyContinue
    if ($command -and $command.Source -notlike '*\WindowsApps\*') { return $command.Source }
    return $null
}

function Find-Ollama {
    $candidates = @(
        "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe",
        "$env:ProgramFiles\Ollama\ollama.exe"
    )
    foreach ($candidate in $candidates) {
        if (Test-Path $candidate) { return $candidate }
    }
    $command = Get-Command ollama -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    return $null
}

$python = Find-Python
if (-not $python) {
    throw 'Instale Python 3.10+ (https://www.python.org/downloads/) e execute este script novamente.'
}

$ollama = Find-Ollama
if (-not $ollama) {
    throw 'Instale o Ollama (https://ollama.com/download) e execute este script novamente.'
}

$ollamaReady = $false
try {
    Invoke-RestMethod 'http://127.0.0.1:11434/api/version' -TimeoutSec 2 | Out-Null
    $ollamaReady = $true
} catch {
    Start-Process -FilePath $ollama -ArgumentList @('serve') -WindowStyle Hidden
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        Start-Sleep -Milliseconds 500
        try {
            Invoke-RestMethod 'http://127.0.0.1:11434/api/version' -TimeoutSec 2 | Out-Null
            $ollamaReady = $true
            break
        } catch { }
    }
}
if (-not $ollamaReady) { throw 'O Ollama não iniciou. Abra o Ollama manualmente e tente de novo.' }

& $ollama list | Out-String | ForEach-Object {
    if ($_ -notmatch [regex]::Escape($model)) {
        Write-Host "Baixando o modelo $model (primeira execução)..." -ForegroundColor Yellow
        & $ollama pull $model
    }
}

$alreadyRunning = $false
try {
    Invoke-RestMethod 'http://127.0.0.1:8091/health' -TimeoutSec 2 | Out-Null
    $alreadyRunning = $true
} catch { }

if (-not $alreadyRunning) {
    Start-Process -FilePath $python -ArgumentList @('addam_service.py') -WorkingDirectory $service -WindowStyle Hidden
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        Start-Sleep -Milliseconds 500
        try {
            Invoke-RestMethod 'http://127.0.0.1:8091/health' -TimeoutSec 3 | Out-Null
            $alreadyRunning = $true
            break
        } catch { }
    }
}
if (-not $alreadyRunning) { throw 'O Addam não iniciou. Confira se a porta 8091 está livre.' }

Write-Host "Addam ativo em http://127.0.0.1:8091 com o modelo $model." -ForegroundColor Green
Write-Host 'No app, abra o chat do Addam e tente novamente.'
