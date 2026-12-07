@echo off
cd /d "%~dp0"
node scripts\run-moebius-lab.mjs
if errorlevel 1 pause
