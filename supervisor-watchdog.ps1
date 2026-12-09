# Watchdog: relaunch the one hidden supervisor if it dies.
# Consolidated 2026-12-10: there used to be two supervisors (generic + standalone
# graphiti) redundantly polling the same ports. Now only
# Desktop\start\hidden-supervisor.ps1 with services.json owns everything
# (litellm:4000, graphiti:8002, embed:8003, atlas:3010, ollama:12134).
# Runs every 5 minutes from the SupervisorWatchdog scheduled task.
# DEPLOYMENT RULE: this file is the repo source; the deployed copy at
# %USERPROFILE%\.local\bin\supervisor-watchdog.ps1 must be updated and verified
# byte-identical after EVERY change here. See hidden-supervisor.ps1 header.
# ponytail: process-count check, not log-heartbeat staleness. Upgrade path if a
# hung-but-alive supervisor ever bites: also check supervisor-yuni.log age.
$ErrorActionPreference = 'Continue'

$script = 'C:\Users\yuni\Desktop\start\hidden-supervisor.ps1'
$config = 'C:\Users\yuni\Desktop\start\services.json'
$log    = 'C:\Users\yuni\Desktop\start\logs\supervisor-yuni.log'

$running = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match [regex]::Escape($script) }
if (-not $running) {
    $line = '[{0}] watchdog: starting hidden-supervisor (Desktop\start)' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    try { Add-Content -Path $log -Value $line -Encoding utf8 } catch {}
    Start-Process -FilePath 'powershell.exe' -ArgumentList "-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`" -ConfigPath `"$config`"" -WindowStyle Hidden | Out-Null
}
