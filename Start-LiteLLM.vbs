Set objShell = CreateObject("WScript.Shell")
objShell.Environment("PROCESS").Item("LITELLM_MASTER_KEY") = "sk-1234"
objShell.Environment("PROCESS").Item("LITELLM_DANGEROUSLY_PERMIT_WEAK_OR_UNSET_MASTER_KEY") = "true"
objShell.Run """C:\Users\yuni\AppData\Roaming\uv\tools\litellm\Scripts\litellm.exe"" --config ""C:\Users\yuni\litellm\litellm_config.yaml"" --host 127.0.0.1 --port 4000", 0, False
