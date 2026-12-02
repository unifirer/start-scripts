@echo off
REM ============================================
REM Graphiti stack bootstrap (hidden supervisor).
REM
REM This used to launch each service with `start /min`, giving every service
REM its own console window. Those windows OWN the processes -- closing one
REM kills the service with no traceback and no Application-log crash entry,
REM which is how graphiti died on 2026-12-02.
REM
REM Now everything runs under a hidden supervisor: no window exists to close,
REM and a service whose port stops listening gets restarted automatically.
REM This file only detaches it and exits -- it never needs to stay open.
REM
REM Supervised: graphiti MCP :8002, embed server :8003.
REM Ollama (:12134) keeps its own autostart and is no longer touched here.
REM ============================================

wscript.exe //B //Nologo "C:\Users\yuni\AppData\Local\Programs\graphiti-mcp\mcp_server\start-graphiti-hidden.vbs"
exit /b 0
