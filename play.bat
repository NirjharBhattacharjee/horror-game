@echo off
rem Double-click to play on Windows. Runs play.ps1, which fetches the pinned Godot once.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0play.ps1" %*
if errorlevel 1 pause
