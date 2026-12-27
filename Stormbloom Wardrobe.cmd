@echo off
setlocal
set "AP_FOLK=%~dp0.local\storm-folk"
set "AP_FOLK_NODE=C:\Program Files\WindowsApps\OpenAI.CodexPrimaryRuntime.v26-1218-836-0_26.1218.836.0_x64__3k8sg7r9htsxt\dependencies\node\bin\node.exe"
if not exist "%AP_FOLK_NODE%" for %%n in (node.exe) do set "AP_FOLK_NODE=%%~$PATH:n"
start "" "C:\Users\james\Tools\GodotJS-upgrade-4.7.2\godot\bin\godot_taa.windows.editor.x86_64.exe" --path "C:\Users\james\Tools\GodotJS-development\battlefield" --script res://storm_wardrobe.gd --resolution 1400x860

