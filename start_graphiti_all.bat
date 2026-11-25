@echo off
REM ============================================
REM Start all Graphiti MCP services as independent windows
REM ============================================

setlocal
set "PYTHONPATH="
set "VIRTUAL_ENV="
set "GRAPHITI_TELEMETRY_ENABLED=false"
set "GOOGLE_GENAI_USE_VERTEXAI=false"

echo Starting services...

REM LiteLLM is started separately by Start-LiteLLM.vbs in this Startup folder.

REM 1. Start Ollama on :12134 if not already listening (OLLAMA_HOST is a user env var)
netstat -ano | findstr ":12134" | findstr "LISTENING" >nul
if errorlevel 1 start "Ollama" /min "C:\Users\yuni\AppData\Local\Programs\Ollama\ollama.exe" serve

REM 2. Start embed server on :8003
start "EmbedServer" /min "C:\Users\yuni\AppData\Local\Programs\Python\Python312\python.exe" "C:\Users\yuni\AppData\Local\Programs\graphiti-mcp\mcp_server\embed_server.py" 8003
timeout /t 3 /nobreak >nul

REM 3. Start Graphiti MCP on :8002 with HTTP transport
start "GraphitiMCP" /min "C:\Users\yuni\AppData\Local\Programs\graphiti-mcp\mcp_server\.venv\Scripts\python.exe" "C:\Users\yuni\AppData\Local\Programs\graphiti-mcp\mcp_server\main.py" --transport http --host 127.0.0.1 --port 8002 --config "C:\Users\yuni\AppData\Local\Programs\graphiti-mcp\mcp_server\config\config-litellm.yaml"

echo Services started. This window can be closed.
echo.
echo Services:
echo   ollama    - http://127.0.0.1:12134
echo   embed     - http://127.0.0.1:8003
echo   graphiti  - http://127.0.0.1:8002/mcp/
echo.
