' Starts every root-level service under one hidden supervisor.
' Window style 0 = hidden, wait-on-return False = detached.
' Nothing here has a window, so there is nothing whose closure can kill a service.
' DEPLOYMENT RULE: after EVERY change, sync the deployed copy in the real Windows
' Startup folder (%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\)
' and verify byte-identical. Startup is not a repo. See hidden-supervisor.ps1.

Option Explicit
Dim sh, ps1
Set sh = CreateObject("WScript.Shell")
ps1 = "C:\Users\yuni\Desktop\start\hidden-supervisor.ps1"
sh.Run "powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & ps1 & """ -ConfigPath ""C:\Users\yuni\Desktop\start\services.json""", 0, False