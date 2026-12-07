@echo off
cd /d "%~dp0"
node scripts\build-native-movement-lab.mjs
if errorlevel 1 exit /b 1
node scripts\run-godot.mjs script res://movement_lab_main.gd
pause

