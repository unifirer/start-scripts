@echo off
REM Compatibility shim. Service entries live in hidden-supervisor.ps1's embedded
REM config, owned by one hidden supervisor, so nothing here starts a visible window.
REM Kept because scripts and muscle memory point at this name.
wscript.exe //B //Nologo "C:\Users\yuni\Desktop\start\Start-All-Services.vbs"
exit /b 0