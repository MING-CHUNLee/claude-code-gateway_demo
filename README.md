# Claude Code Gateway Demo

Run [Claude Code](https://docs.anthropic.com/en/docs/claude-code) powered by **Google Gemini API** through a local [LiteLLM](https://github.com/BerriAI/litellm) proxy — fully Dockerized, isolated, and reversible.

## Architecture

```
┌─────────────┐       ┌──────────────────┐       ┌──────────────────┐
│ Claude Code  │──────▶│  LiteLLM Proxy   │──────▶│  Google Gemini   │
│   (CLI)      │       │  (Docker:4000)   │       │     API          │
│              │       │                  │       │                  │
│ Thinks it's  │       │ Translates API   │       │ Actually serves  │
│ talking to   │       │ requests from    │       │ the response     │
│ Anthropic    │       │ Anthropic format │       │ using gemini-    │
│              │       │ to Gemini format │       │ 2.5-flash        │
└─────────────┘       └──────────────────┘       └──────────────────┘
```

### Key Concepts

- **Zero global config changes** — All overrides are session-scoped environment variables. Your default Claude Code setup remains untouched.
- **Docker-based isolation** — The LiteLLM proxy runs in a container. Start it, use it, remove it — no residue.
- **Secure API key management** — Keys are loaded from a `.env` file that is excluded from version control.

## Prerequisites

| Requirement | How to Check |
|---|---|
| Docker Desktop | `docker info` |
| Claude Code CLI | `claude --version` |
| Google Gemini API Key | [Get one here](https://aistudio.google.com/apikey) |

## Quick Start

### 1. Clone the repo

```bash
git clone https://github.com/MING-CHUNLee/claude-code-gateway_demo.git
cd claude-code-gateway_demo
```

### 2. Create your `.env` file

```bash
echo "GEMINI_API_KEY=your_google_api_key_here" > .env
```

> ⚠️ Never commit your `.env` file. It is already listed in `.gitignore`.

### 3. Start the demo

**Windows (PowerShell):**

```powershell
.\demo.ps1 start
```

**Linux / macOS (Bash):**

```bash
sh demo.sh start
```

### 4. Use Claude Code

Once the proxy is healthy, simply run:

```bash
claude
```

Claude Code will now route all requests through the local LiteLLM proxy to Google Gemini.

### 5. Stop the demo

**Windows (PowerShell):**

```powershell
.\demo.ps1 stop
```

**Linux / macOS (Bash):**

```bash
sh demo.sh stop
```

All environment overrides are cleared and your default Claude Code config is restored.

## Available Commands

### PowerShell (`demo.ps1`)

| Command | Description |
|---|---|
| `.\demo.ps1 start` | Start the proxy and configure environment |
| `.\demo.ps1 stop` | Stop the proxy and restore defaults |
| `.\demo.ps1 logs` | Stream filtered proxy logs (shows model routing) |
| `.\demo.ps1 status` | Check container and environment status |

### Bash (`demo.sh`)

| Command | Description |
|---|---|
| `sh demo.sh start` | Start the proxy and configure environment |
| `sh demo.sh stop` | Stop the proxy and restore defaults |
| `sh demo.sh logs` | Stream proxy logs |

## File Structure

```
claude-code-gateway_demo/
├── .env                    # Your API key (git-ignored)
├── .gitignore              # Excludes .env from version control
├── litellm_config.yaml     # LiteLLM model routing configuration
├── demo.ps1                # One-click script for Windows (PowerShell)
├── demo.sh                 # One-click script for Linux/macOS (Bash)
└── README.md               # This file
```

## Configuration

### `litellm_config.yaml`

This file maps Claude Code's model requests to Gemini:

```yaml
litellm_settings:
  drop_params: true           # Ignore unsupported params (e.g., context_management)

model_list:
  - model_name: claude-sonnet-4-6
    litellm_params:
      model: gemini/gemini-2.5-flash
      api_key: os.environ/GEMINI_API_KEY
  - model_name: claude-sonnet-4-20250514
    litellm_params:
      model: gemini/gemini-2.5-flash
      api_key: os.environ/GEMINI_API_KEY
  - model_name: claude-haiku-4-5-20251001
    litellm_params:
      model: gemini/gemini-2.5-flash
      api_key: os.environ/GEMINI_API_KEY
  - model_name: claude-haiku-4-5
    litellm_params:
      model: gemini/gemini-2.5-flash
      api_key: os.environ/GEMINI_API_KEY
```

- `drop_params: true` is required because Claude Code sends parameters that Gemini does not support.
- Multiple `model_name` entries are needed because Claude Code requests different model names for different tasks.
- To use a different Gemini model (e.g., `gemini-2.5-pro`), change the `model` field under `litellm_params`.

## How to Verify It Works

### Method 1: Check proxy logs (recommended)

```powershell
.\demo.ps1 logs
```

You should see lines like:

```
selected model name for cost calculation: gemini/gemini-2.5-flash
Model=gemini-2.5-flash; cost=0.005424
POST /v1/messages?beta=true HTTP/1.1 200 OK
```

This confirms requests are routed to Gemini.

### Method 2: Full debug logs

```powershell
docker logs --tail 100 litellm-gemini-proxy
```

Look for `RAW GEMINI CHUNK` in the output — this shows the raw response from Google's API, proving Gemini is the actual model serving the response.

> **Note:** Claude Code will still identify itself as "Claude" because its system prompt instructs the model to do so. This is expected. The proxy logs are the authoritative proof of which model is actually responding.

## Troubleshooting

| Symptom | Solution |
|---|---|
| `Authentication Error` | Ensure you ran `.\demo.ps1 start` in the **same** terminal session before running `claude`. |
| `Connection Refused` | Run `docker ps` to check if the container is running. If not, run `.\demo.ps1 start` again. |
| `Invalid model name` | A new model name was requested by Claude Code. Add it to `litellm_config.yaml` and restart. Run `.\demo.ps1 logs` to see which model name is missing. |
| `429 Too Many Requests` | Gemini API free tier quota exceeded. Wait for daily reset or switch to `gemini-2.5-flash` which has higher free limits. |
| `Config file not found` (Bash on Windows) | Use `demo.ps1` instead of `demo.sh` on Windows. The Bash script has path compatibility issues with Git Bash/MSYS2. |
| `UnsupportedParamsError: context_management` | Ensure `litellm_settings.drop_params: true` is set in `litellm_config.yaml`. |
| Port 4000 already in use | Run `netstat -ano | findstr :4000` (Windows) or `lsof -i :4000` (macOS/Linux) to find the conflicting process. |

## How It Works

1. **`demo.ps1 start`** reads your API key from `.env`, starts a LiteLLM Docker container with the config file mounted, and waits for the health check to pass.
2. **Session-scoped environment variables** (`ANTHROPIC_BASE_URL` and `ANTHROPIC_API_KEY`) redirect Claude Code to the local proxy instead of Anthropic's servers.
3. **LiteLLM** receives requests in Anthropic's API format, translates them, and forwards them to Google's Gemini API.
4. **`demo.ps1 stop`** removes the container and clears the environment variables. Your system returns to its default state.

## Security Notes

- API keys are stored in `.env` which is git-ignored. Never commit API keys.
- The `ANTHROPIC_API_KEY` set during the demo is a placeholder — it is not a real Anthropic key. LiteLLM requires this header to be present but does not validate it.
- Consider rotating your Gemini API key after public demos, as it may appear in proxy logs.

## License

MIT