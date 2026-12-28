@echo off
set "GODOT=%USERPROFILE%\Documents\Godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found at:
  echo   %GODOT%
  pause
  exit /b 1
)
rem A throwaway world for trying the grass samples. Your saved worlds are not touched.
start "" "%GODOT%" --path "%~dp0." -s res://tools/grass_samples/grass_samples.gd
