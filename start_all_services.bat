@echo off
REM ============================================
REM Start all local services (litellm, graphiti, embed, ollama).
REM
REM This used to launch each service with `start /min`, giving every service its
REM own console window. Those windows OWN the processes -- closing one kills the
REM service with no traceback and no Application-log crash entry, which is how
REM graphiti died on 2026-12-02.
REM
REM Now one hidden supervisor owns them all: no window exists to close, output
REM goes to logs\, and a service whose port stops listening is relaunched.
REM This file only detaches it and exits.
REM
REM Service list: embedded in hidden-supervisor.ps1 (no external config file).
REM ============================================

wscript.exe //B //Nologo "C:\Users\yuni\Desktop\start\Start-All-Services.vbs"
exit /b 0