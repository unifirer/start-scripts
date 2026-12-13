@echo off
REM MMO beads sync - runs every 5 min from the \MMO-Beads-Sync scheduled task
REM via mmo-beads-sync-hidden.vbs (hidden, no visible console).
REM Log: %TEMP%\mmo-beads-sync.log
cd /d "J:\!!!my-programs\MMO-windows"
echo === %DATE% %TIME% === >> "%TEMP%\mmo-beads-sync.log"
"C:\Users\yuni\go\bin\bd.exe" sync >> "%TEMP%\mmo-beads-sync.log" 2>&1
exit /b 0
