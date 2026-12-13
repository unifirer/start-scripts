' Hidden launcher for supervisor-watchdog.ps1 - style 0 = hidden, no wait.
' Scheduled task \SupervisorWatchdog (logon + PT5M) points here. Script-relative,
' so this file and supervisor-watchdog.ps1 stay together wherever the repo lives.
Option Explicit
Dim sh, fso, dir
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
sh.Run "powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\supervisor-watchdog.ps1""", 0, False
