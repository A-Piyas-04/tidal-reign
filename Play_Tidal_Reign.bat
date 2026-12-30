@echo off
rem Starts Tidal Reign. If Godot moves, change the path on the next line.
set "GODOT=F:\App Installers\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found at "%GODOT%". Edit this file to fix the path.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0game"
