@echo off
REM ============================================================
REM OPTIONAL local embed server on 127.0.0.1:8003 (sentence-transformers).
REM NOT auto-launched: Graphiti uses Voyage cloud embeddings by default
REM (config-litellm.yaml embedder provider=voyage). Run this manually,
REM or re-add an embed-server entry to hidden-supervisor.ps1, only if
REM you switch the embedder back to the local :8003 endpoint.
REM Repo copy: Desktop\start\embed_server.py (source of truth).
REM The graphiti-mcp copy is kept in sync as fallback; prefer this one.
REM Logs go to logs\ beside this script.
REM ============================================================
setlocal
set "PYTHONPATH="
set "VIRTUAL_ENV="
set "SCRIPT_DIR=%~dp0"

cd /d "%SCRIPT_DIR%"
if not exist "logs" mkdir "logs"

echo [%DATE% %TIME%] starting embed server on 8003 >> "logs\embed-server.log"
"C:\Users\yuni\AppData\Local\Programs\Python\Python312\python.exe" -u "%SCRIPT_DIR%embed_server.py" 8003 >> "logs\embed-server.log" 2>&1
echo [%DATE% %TIME%] embed server exited with code %ERRORLEVEL% >> "logs\embed-server.log"
