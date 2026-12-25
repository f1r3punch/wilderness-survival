@echo off
set "GODOT=%USERPROFILE%\Documents\Godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found at:
  echo   %GODOT%
  echo If you moved it, edit this file and change the path on the second line.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."
