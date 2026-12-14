# Generic hidden-window supervisor.
#
# Why this exists: a launcher that runs a service directly (or via
# `start /min`) gives that service its own console window, and the window owns
# the process. Closing the window kills the service instantly with no traceback
# and no Application-log crash entry. That is how graphiti died on 2026-12-02.
#
# This script gives every service the same treatment: no window exists to close,
# stdout/stderr land in a per-service log, and a service whose port stops
# listening is relaunched.
#
# Service list: embedded in $embeddedConfig below (single-quoted here-string).
# No external config file is required, so any copy of this script (repo or
# Startup folder) runs standalone with nothing beside it. Entry schema:
#   { "name": "litellm", "port": 4000, "grace": 90,
#     "exe": "C:\\path\\litellm.exe", "args": ["--config", "..."],
#     "cwd": "C:\\path", "env": { "KEY": "value" } }
# `script` may be used instead of `exe` to run a .cmd/.ps1 hidden.
#
# DEPLOYMENT RULE: this repo (Desktop\start) is the source of truth, but the real
# Windows Startup folder holds deployed copies used by bare logon launches.
# After EVERY change to a file that has a deployed copy, sync the copy in the
# same commit session and verify byte-identical:
#   %APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\hidden-supervisor.ps1
#   %APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\Start-All-Services.vbs
#   %APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\start_all_services.bat
#   %APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\start_graphiti_all.bat
# No config or data files are deployed beside these scripts: the Startup
# folder holds only auto-start scripts, and the service list is embedded
# in this supervisor, so there is nothing else for a copy to depend on.
# The Startup folder is NOT a git repo; never commit there. The watchdog and
# MMO sync run in place from this repo via supervisor-watchdog-hidden.vbs and
# mmo-beads-sync-hidden.vbs (scheduled tasks \SupervisorWatchdog and
# \MMO-Beads-Sync); neither has a deployed copy elsewhere.
# The VBS in Startup points straight at this repo copy, so logon normally runs
# the repo version; the Startup copies are the fallback for bare launches.

$ErrorActionPreference = 'Continue'

# Embedded service list (JSON, single-quoted here-string: no interpolation,
# no escaping). Inline so no external config file is required beside any
# deployed copy of this script.
$embeddedConfig = @'
[
  {
    "name": "litellm",
    "port": 4000,
    "health": "/health/liveliness",
    "grace": 120,
    "exe": "C:\\Users\\yuni\\AppData\\Roaming\\uv\\tools\\litellm\\Scripts\\litellm.exe",
    "args": ["--config", "C:\\Users\\yuni\\litellm\\litellm_config.yaml", "--host", "127.0.0.1", "--port", "4000"],
    "cwd": "C:\\Users\\yuni\\litellm",
    "env": {
      "LITELLM_MASTER_KEY": "sk-1234",
      "LITELLM_DANGEROUSLY_PERMIT_WEAK_OR_UNSET_MASTER_KEY": "true"
    }
  },
  {
    "name": "graphiti-mcp",
    "port": 8002,
    "health": "/health",
    "grace": 100,
    "script": "C:\\Users\\yuni\\AppData\\Local\\Programs\\graphiti-mcp\\mcp_server\\run-graphiti-http.cmd"
  },
  {
    "name": "embed-server",
    "port": 8003,
    "health": "/health",
    "grace": 150,
    "ifUsed": true,
    "script": "C:\\Users\\yuni\\Desktop\\start\\run-embed-server.cmd"
  },
  {
    "name": "atlas-mcp",
    "port": 3010,
    "health": "/",
    "grace": 90,
    "exe": "C:\\nvm4w\\nodejs\\node.exe",
    "args": ["dist\\index.js"],
    "cwd": "J:\\Programs\\npm-global\\node_modules\\atlas-mcp-server",
    "env": {
      "NEO4J_URI": "bolt://localhost:7687",
      "NEO4J_USER": "neo4j",
      "NEO4J_PASSWORD": "password2",
      "LOG_LEVEL": "info",
      "MCP_TRANSPORT_TYPE": "http",
      "MCP_HTTP_PORT": "3010",
      "BACKUP_FILE_DIR": "J:\\Programs\\npm-global\\node_modules\\atlas-mcp-server\\astlas-backups"
    }
  },
  {
    "name": "ollama",
    "port": 12134,
    "health": "/",
    "grace": 60,
    "exe": "C:\\Users\\yuni\\AppData\\Local\\Programs\\Ollama\\ollama.exe",
    "args": ["serve"]
  }
]
'@

# Logs always land in the canonical repo logs dir, whichever copy of this
# script was launched, so a bare Startup launch creates nothing in Startup.
$logDir = 'C:\Users\yuni\Desktop\start\logs'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
$log = Join-Path $logDir ('supervisor-' + $env:USERNAME + '.log')

function Write-Log([string]$Message) {
    # Each supervisor holds no open handle between writes. Add-Content opens,
    # writes and closes per call, so several supervisors sharing one log never
    # block each other, and a reader (tail/Get-Content) can always read.
    $line = '[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    # -ErrorAction Stop is required: Add-Content errors are non-terminating, so
    # without it a missing log dir prints straight to the console (the tasks.txt
    # spam) and the catch/retry below never runs.
    try { Add-Content -Path $log -Value $line -Encoding utf8 -ErrorAction Stop }
    catch { Start-Sleep -Milliseconds 100; Add-Content -Path $log -Value $line -Encoding utf8 -ErrorAction SilentlyContinue }
}

# embed-server (:8003) is conditional ("ifUsed": true): the supervisor does
# NOT cold-start it (Graphiti uses Voyage cloud embeddings by default, so
# nothing calls :8003 day to day), but once it is running -- launched
# manually via Desktop\start\run-embed-server.cmd -- the supervisor adopts
# it: health-probes it every cycle and relaunches it if it dies. Adoption
# is proven by the HTTP /health probe succeeding (or a relaunch in flight);
# a cold embed still loading its model does not answer yet, so adoption
# also accepts a live embed_server.py process (thrashing probes alone can
# never false-adopt: HTTP health, not bare TCP, is the liveness signal).
#
# Liveness is an HTTP GET to each service's "health" path, not a bare TCP
# connect: a bare connect parks a ThreadingHTTPServer handler thread in
# readline() forever (embed hit 12k threads), and a hung-but-listening
# process looks healthy to TCP. Any HTTP response (incl. 404/401 from the
# app) counts as up; only transport failure/timeout counts as down.
function Test-Service([int]$Port, [string]$Health) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $req = [System.Net.HttpWebRequest]::Create("http://127.0.0.1:$Port$Health")
    $req.Timeout = 3000
    $req.ReadWriteTimeout = 3000
    $req.Method = 'GET'
    try {
        $resp = $req.GetResponse()
        $resp.Close()
        $sw.Stop()
        if ($sw.ElapsedMilliseconds -gt 1000) { Write-Log ("probe slow port {0}: {1}ms" -f $Port, $sw.ElapsedMilliseconds) }
        return $true
    } catch [System.Net.WebException] {
        $sw.Stop()
        if ($_.Exception.Response) {
            # App answered with an error status: alive (e.g. atlas 404).
            try { $_.Exception.Response.Close() } catch {}
            return $true
        }
        return $false
    } catch {
        return $false
    }
}

$jsonText = $embeddedConfig
$parsed   = $jsonText | ConvertFrom-Json
# ConvertFrom-Json unwraps a single-element array, so a one-service config
# arrives as a bare object. Normalise both shapes to a list.
$raw = if ($parsed -is [System.Array]) { $parsed } else { @($parsed) }

# Service-scoped env is applied per child, not to this process. A shared
# supervisor must not leak one service's secrets into another's environment.

# Environment inherited by every child. A .cmd that needs more sets it itself.
$env:PYTHONPATH                 = ''
$env:VIRTUAL_ENV                = ''
$env:GRAPHITI_TELEMETRY_ENABLED = 'false'
$env:GOOGLE_GENAI_USE_VERTEXAI  = 'false'
$env:NOUS_USER_TAG              = 'user=yuni'

$services = @()
foreach ($svc in $raw) {
    $entry = @{ Name = $svc.name; Port = [int]$svc.port; Grace = if ($svc.grace) { [int]$svc.grace } else { 90 }; Health = if ($svc.health) { [string]$svc.health } else { '/' }; IfUsed = [bool]$svc.ifUsed }
    if ($svc.script) {
        $entry['File'] = $svc.script
        $entry['Kind'] = 'script'
    } else {
        $entry['File'] = $svc.exe
        $entry['Kind'] = 'exe'
        $entry['Args'] = @($svc.args)
    }
    if ($svc.cwd) { $entry['Cwd'] = $svc.cwd }
    if ($svc.env) {
        $envMap = @{}
        foreach ($p in $svc.env.PSObject.Properties) { $envMap[$p.Name] = [string]$p.Value }
        $entry['Env'] = $envMap
    }
    $services += $entry
}

# Singleton guard (added 2026-12-13): the old no-mutex design assumed losing
# starters exit fast. They do not: litellm.exe is a py wrapper that spawns a
# python child which blocks binding :4000 and hangs during import instead of
# exiting, and every extra supervisor re-probes embed's flaky TCP connect,
# so 4 supervisors piled 695 processes / 247 GB commit onto the box.
# A named mutex is machine-global and cross-session, so the logon supervisor
# still wins over later manual launches (the case the old comment feared).
# shortcut: one supervisor per machine; a second user session cannot run its own.
$supMutex = New-Object System.Threading.Mutex($false, 'Global\HiddenSupervisor-yuni')
if (-not $supMutex.WaitOne(0)) {
    Write-Log 'supervisor: another instance already running - exiting'
    return
}
# ponytail: log is capped by rotation on start, not by size. Upgrade path is a
# size check inside Write-Log if this ever grows past a few MB.
if ((Test-Path $log) -and ((Get-Item $log).Length -gt 2MB)) {
    Move-Item -Path $log -Destination ($log + '.1') -Force
}
Write-Log ('supervisor started for: ' + (($services | ForEach-Object { $_.Name }) -join ', '))

$startedAt = @{}
$adopted = @{}
$loopCount = 0
while ($true) {
    # ponytail: heartbeat makes a dead supervisor diagnosable from the log tail.
    # Upgrade path: watchdog keys off this line going stale; today it just counts processes.
    try {
        $loopCount++
        if ($loopCount % 15 -eq 0) { Write-Log ('heartbeat loop=' + $loopCount) }
    foreach ($svc in $services) {
        if (Test-Service $svc.Port $svc.Health) {
            if ($svc.IfUsed -and -not $adopted.ContainsKey($svc.Name)) {
                Write-Log ('{0}: adopted (already running, now managed)' -f $svc.Name)
                $adopted[$svc.Name] = $true
            }
            if ($startedAt.ContainsKey($svc.Name)) {
                Write-Log ('{0}: up on {1}' -f $svc.Name, $svc.Port)
                $startedAt.Remove($svc.Name)
            }
            continue
        }

        # A cold start can take a minute to bind. Do not stack duplicates.
        if ($startedAt.ContainsKey($svc.Name)) {
            $age = ((Get-Date) - $startedAt[$svc.Name]).TotalSeconds
            if ($age -lt $svc.Grace) { continue }
            Write-Log ('{0}: still down after {1:N0}s - relaunching' -f $svc.Name, $age)
        } elseif ($svc.IfUsed -and -not $adopted.ContainsKey($svc.Name)) {
            # Not running and never adopted: leave it off (not required).
            # Adoption below only fires on a live, healthy embed process.
            $proc = Get-CimInstance Win32_Process -Filter "Name='python.exe'" -ErrorAction SilentlyContinue |
                Where-Object { $_.CommandLine -match 'embed_server\.py' } | Select-Object -First 1
            if (-not $proc) { continue }
            Write-Log ('{0}: detected running (model loading?) - adopting, will manage' -f $svc.Name)
            $adopted[$svc.Name] = $true
            $startedAt[$svc.Name] = Get-Date
            continue
        }

        Write-Log ('{0}: port {1} not listening - starting' -f $svc.Name, $svc.Port)

        # Per-service env is set in this process only for the duration of the
        # Start-Process call, then restored, so services stay isolated.
        $savedEnv = @{}
        if ($svc.ContainsKey('Env')) {
            foreach ($k in $svc.Env.Keys) {
                $savedEnv[$k] = [System.Environment]::GetEnvironmentVariable($k, 'Process')
                [System.Environment]::SetEnvironmentVariable($k, $svc.Env[$k], 'Process')
            }
        }

        $sp = @{ FilePath = $svc.File; WindowStyle = 'Hidden' }
        if ($svc.ContainsKey('Cwd')) { $sp['WorkingDirectory'] = $svc.Cwd }
        if ($svc.Kind -eq 'script') {
            if ($svc.File -like '*.ps1') {
                $sp['FilePath'] = 'powershell.exe'
                $sp['ArgumentList'] = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', $svc.File)
            } else {
                $sp['FilePath'] = 'cmd.exe'
                $sp['ArgumentList'] = @('/c', $svc.File)
            }
        } elseif ($svc.Args.Count -gt 0) {
            $sp['ArgumentList'] = $svc.Args
        }
        Start-Process @sp | Out-Null

        if ($svc.ContainsKey('Env')) {
            foreach ($k in $savedEnv.Keys) {
                [System.Environment]::SetEnvironmentVariable($k, $savedEnv[$k], 'Process')
            }
        }

        $startedAt[$svc.Name] = Get-Date
    }
    Start-Sleep -Seconds 20
    } catch {
        # Never let one bad iteration kill the supervisor. The Dec 2026 outage
        # was this loop dying silently, leaving every service unsupervised.
        Write-Log ('loop error (continuing): ' + $_.Exception.Message)
        Start-Sleep -Seconds 10
    }
}