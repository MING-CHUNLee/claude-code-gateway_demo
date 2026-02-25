#!/bin/bash
set -e

ACTION=${1:-start}
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env"

case "$ACTION" in
    start)
    echo "🚀 Starting LiteLLM Demo Environment..."

    # 從 .env 讀取 API Key
    if [ -f "$ENV_FILE" ]; then
        echo "📄 Loading API key from .env ..."
        export $(grep -v '^#' "$ENV_FILE" | xargs)
    else
        echo "❌ .env file not found!"
        echo "👉 請建立 .env 檔案，內容如下："
        echo '   GEMINI_API_KEY=你的金鑰'
        exit 1F
    fi

    # 確認 Key 有讀到
    if [ -z "$GEMINI_API_KEY" ]; then
        echo "❌ GEMINI_API_KEY is empty in .env"
        exit 1
    fi
    echo "✅ API Key loaded (${GEMINI_API_KEY:0:10}...)"

    # 檢查 port 4000 是否被佔用
    if lsof -i :4000 > /dev/null 2>&1; then
        echo "❌ Port 4000 is already in use!"
        echo "👉 執行 lsof -i :4000 查看佔用的程式"
        exit 1
    fi

    # 啟動 Docker
    docker run -d \
        --name litellm-gemini-proxy \
        -p 4000:4000 \
        -e GEMINI_API_KEY="$GEMINI_API_KEY" \
        -v "$SCRIPT_DIR/litellm_config.yaml:/app/config.yaml" \
        ghcr.io/berriai/litellm:main-latest \
        --config /app/config.yaml --port 4000

    # 健康檢查
    echo "⏳ Waiting for proxy to be ready..."
    for i in $(seq 1 30); do
        if curl -sf http://localhost:4000/health > /dev/null 2>&1; then
            echo "✅ LiteLLM proxy is healthy!"
            break
        fi
        if [ "$i" -eq 30 ]; then
            echo "❌ Proxy failed to start. Check logs:"
            echo "   docker logs litellm-gemini-proxy"
            exit 1
        fi
        sleep 1
    done

    # 設定 Claude Code 環境變數 + 開新 shell
    echo ""
    echo "🎯 Demo environment is ready!"
    echo "==========================================="
    echo "  在這個 shell 中執行 claude 即可開始 Demo"
    echo "  結束後輸入 exit 離開，再執行 ./demo.sh stop"
    echo "==========================================="
    echo ""

    ANTHROPIC_BASE_URL="http://localhost:4000" \
    ANTHROPIC_API_KEY="sk-ant-api03-demo-placeholder" \
    exec "$SHELL"
    ;;

    stop)
    echo "🧹 Cleaning up Demo Environment..."
    docker stop litellm-gemini-proxy 2>/dev/null || true
    docker rm litellm-gemini-proxy 2>/dev/null || true
    echo "✅ Container removed."
    echo "✅ Original Claude Code environment is safe."
    ;;

    logs)
    docker logs -f litellm-gemini-proxy
    ;;

  *)
    echo "Usage: $0 {start|stop|logs}"
    echo ""
    echo "  start  - 啟動 LiteLLM proxy + 進入 Demo shell"
    echo "  stop   - 關閉並移除 Docker container"
    echo "  logs   - 查看 LiteLLM proxy 的即時日誌"
    ;;
esac