@echo off
setlocal EnableExtensions
rem Monitor stock foxhound (Series S + on-screen stats). See scripts\Monitor-Foxhound.ps1.
if "%~1"=="" (
  echo Usage: Monitor-Foxhound.cmd "C:\path\to\title-folder" ["C:\path\to\foxhound-windows-x64"]
  echo Or set VICTORY_GAME_DIR and run without args.
  exit /b 2
)
set "GAME=%~1"
set "VDIR=%~2"
if "%VDIR%"=="" if exist "%~dp0victory.exe" set "VDIR=%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Monitor-Foxhound.ps1" -GameDir "%GAME%" -VictoryDir "%VDIR%"
exit /b %errorlevel%
