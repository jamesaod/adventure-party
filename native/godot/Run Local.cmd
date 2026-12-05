@echo off
cd /d "%~dp0..\.."
node scripts/run-godot.mjs play
if errorlevel 1 pause
