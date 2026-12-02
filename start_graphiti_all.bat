@echo off
REM Compatibility shim. The per-service launchers now live in services.json and
REM are owned by one hidden supervisor, so nothing here starts a visible window.
REM Kept because scripts and muscle memory point at this name.
wscript.exe //B //Nologo "C:\Users\yuni\Desktop\start\Start-All-Services.vbs"
exit /b 0