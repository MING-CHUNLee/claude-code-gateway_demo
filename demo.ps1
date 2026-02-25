param(
    [Parameter(Position=0)]
    [ValidateSet("start", "stop", "logs", "status")]
    [string]$Action = "start"
)

$ContainerName = "litellm-gemini-proxy"
$Port = 4000
$ConfigFile = "litellm_config.yaml"

function Start-Demo {
    Write-Host "`n🚀 Starting LiteLLM Demo Environment..." -ForegroundColor Cyan

    # 1. 檢查 Docker
    try { docker info *>$null } catch {
        Write-Host "❌ Docker is not running. Please start Docker Desktop first." -ForegroundColor Red
        return
    }

    # 2. 讀取 .env
    Write-Host "📄 Loading API key from .env ..." -ForegroundColor White
    if (-not (Test-Path ".env")) {
        Write-Host "❌ .env file not found. Create one with: GEMINI_API_KEY=your_key_here" -ForegroundColor Red
        return
    }
    $envContent = Get-Content ".env" | Where-Object { $_ -match "GEMINI_API_KEY=(.+)" }
    $apiKey = $Matches[1]
    if (-not $apiKey) {
        Write-Host "❌ GEMINI_API_KEY not found in .env" -ForegroundColor Red
        return
    }
    Write-Host "✅ API Key loaded ($($apiKey.Substring(0,10))...)" -ForegroundColor Green

    # 3. 檢查 config
    if (-not (Test-Path $ConfigFile)) {
        Write-Host "❌ $ConfigFile not found." -ForegroundColor Red
        return
    }

    # 4. 清理舊的 container
    docker stop $ContainerName 2>$null | Out-Null
    docker rm $ContainerName 2>$null | Out-Null

    # 5. 啟動 LiteLLM
    Write-Host "🐳 Starting LiteLLM proxy container..." -ForegroundColor White
    $configPath = (Resolve-Path $ConfigFile).Path
    docker run -d `
        --name $ContainerName `
        -p "${Port}:${Port}" `
        -e "GEMINI_API_KEY=$apiKey" `
        -v "${configPath}:/app/config.yaml" `
        ghcr.io/berriai/litellm:main-latest `
        --config /app/config.yaml --port $Port

    # 6. 等待 proxy 就緒
    Write-Host "⏳ Waiting for proxy to be ready..." -ForegroundColor Yellow
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Seconds 2
        try {
            $response = Invoke-RestMethod -Uri "http://localhost:${Port}/health" -TimeoutSec 2 -ErrorAction Stop
            if ($response) { $ready = $true; break }
        } catch { }
        Write-Host "." -NoNewline
    }

    if (-not $ready) {
        Write-Host "`n❌ Proxy failed to start. Check logs with: .\demo.ps1 logs" -ForegroundColor Red
        return
    }

    Write-Host "`n✅ LiteLLM proxy is healthy!" -ForegroundColor Green

    # 7. 設定環境變數
    $env:ANTHROPIC_BASE_URL = "http://localhost:${Port}"
    $env:ANTHROPIC_API_KEY = "sk-ant-api03-demo-placeholder"

    Write-Host ""
    Write-Host "===========================================" -ForegroundColor Cyan
    Write-Host "  🎯 Demo environment is ready!" -ForegroundColor Green
    Write-Host ""
    Write-Host "  Now type: claude" -ForegroundColor White
    Write-Host "  To stop:  .\demo.ps1 stop" -ForegroundColor White
    Write-Host "===========================================" -ForegroundColor Cyan
    Write-Host ""
}

function Stop-Demo {
    Write-Host "🛑 Stopping demo environment..." -ForegroundColor Yellow
    docker stop $ContainerName 2>$null | Out-Null
    docker rm $ContainerName 2>$null | Out-Null
    Remove-Item Env:ANTHROPIC_BASE_URL -ErrorAction SilentlyContinue
    Remove-Item Env:ANTHROPIC_API_KEY -ErrorAction SilentlyContinue
    Write-Host "✅ Demo stopped. Environment restored to default." -ForegroundColor Green
}

function Show-Logs {
    docker logs -f $ContainerName 2>&1 | Select-String "gemini|200 OK|400|500|error|model="
}

function Show-Status {
    Write-Host "`n📊 Demo Status:" -ForegroundColor Cyan
    $container = docker ps --filter "name=$ContainerName" --format "{{.Status}}" 2>$null
    if ($container) {
        Write-Host "  Container: ✅ Running ($container)" -ForegroundColor Green
    } else {
        Write-Host "  Container: ❌ Not running" -ForegroundColor Red
    }
    Write-Host "  ANTHROPIC_BASE_URL: $($env:ANTHROPIC_BASE_URL ?? '(not set)')"
    Write-Host ""
}

switch ($Action) {
    "start"  { Start-Demo }
    "stop"   { Stop-Demo }
    "logs"   { Show-Logs }
    "status" { Show-Status }
}