' Hidden launcher for mmo-beads-sync.cmd - style 0 = hidden, no wait.
' Scheduled task \MMO-Beads-Sync (PT5M) points here. Script-relative, so this
' file and mmo-beads-sync.cmd stay together wherever the repo lives.
Option Explicit
Dim sh, fso, dir
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
sh.Run """" & dir & "\mmo-beads-sync.cmd""", 0, False
