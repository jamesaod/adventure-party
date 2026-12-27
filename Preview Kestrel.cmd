@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -Command "if(Get-Process Adventure*,godot* -ErrorAction SilentlyContinue){Write-Host 'Please close Adventure Party first.';exit 1}"
if errorlevel 1 (pause & exit /b 1)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\run-development.ps1" script "%~dp0scripts\preview_kestrel.gd"
if errorlevel 1 pause
