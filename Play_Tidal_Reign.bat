@echo off
rem Starts Tidal Reign: the finished build if there is one, otherwise the project through Godot.
if exist "%~dp0builds\windows\Tidal Reign.exe" (
  start "" "%~dp0builds\windows\Tidal Reign.exe"
  exit /b 0
)
rem If Godot moves, change the path on the next line.
set "GODOT=F:\App Installers\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found at "%GODOT%". Edit this file to fix the path.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0game"
