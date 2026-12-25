@echo off
set "GODOT=%USERPROFILE%\Documents\Godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found at:
  echo   %GODOT%
  pause
  exit /b 1
)
rem The mouse stands in for a finger.
start "" "%GODOT%" --path "%~dp0." -- --touch
