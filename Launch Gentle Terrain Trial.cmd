@echo off
cd /d "%~dp0"
setlocal
set AP_GENTLE_CONTOURS=1
node scripts\run-godot.mjs play
if errorlevel 1 pause
endlocal
