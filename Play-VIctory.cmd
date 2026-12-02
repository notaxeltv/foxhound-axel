@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem Profiles:
rem   rtx3080           - default on this PC (RTX 3080 12 GB, Ryzen 9 5950X, 32 GB)
rem   pareto-residency  - earlier residency experiment (Series S, levels on demand)
if "%~1"=="" set "profile=rtx3080"
if not "%~1"=="" set "profile=%~1"
if /i not "%profile%"=="rtx3080" if /i not "%profile%"=="pareto-residency" (
  echo Usage: Play-VIctory.cmd [rtx3080^|pareto-residency] 1>&2
  exit /b 2
)
if not defined VICTORY_GAME_DIR set "VICTORY_GAME_DIR=%~dp0..\game"
rem Local copy used on this PC (also set in victory.toml).
if not exist "%VICTORY_GAME_DIR%\" if exist "C:\Giochi\Grand Theft Auto 6 PC PORT\" (
  set "VICTORY_GAME_DIR=C:\Giochi\Grand Theft Auto 6 PC PORT"
)
if not exist "%VICTORY_GAME_DIR%\" (
  echo Set VICTORY_GAME_DIR to the folder of your own copy of the title. 1>&2
  echo Tried: "%VICTORY_GAME_DIR%" 1>&2
  pause
  exit /b 2
)
rem Prefer a fresh local build; then an installed rtx3080 binary; then the older package name.
set "runner=%~dp0target\release\victory.exe"
if not exist "%runner%" set "runner=%~dp0victory-3d-rtx3080.exe"
if not exist "%runner%" set "runner=%~dp0victory-3d-rtx-pareto-residency.exe"
if not exist "%runner%" (
  echo Build first: powershell -ExecutionPolicy Bypass -File .\scripts\build-victory.ps1 1>&2
  echo Or extract a Windows release next to this script. 1>&2
  exit /b 2
)

rem Shared machinery (both profiles)
if not defined VICTORY_THIN set "VICTORY_THIN=1"
if not defined VICTORY_RELAY set "VICTORY_RELAY=2"
if not defined VICTORY_WIDE_BACK set "VICTORY_WIDE_BACK=1"
if not defined VICTORY_CARD_REHASH_RUNS set "VICTORY_CARD_REHASH_RUNS=1"
if not defined VICTORY_JOIN_COPIES set "VICTORY_JOIN_COPIES=1"
if not defined VICTORY_INDIRECT_WINDOW set "VICTORY_INDIRECT_WINDOW=1"
if not defined VICTORY_RELAY_COPY set "VICTORY_RELAY_COPY=1"
if not defined VICTORY_CARD_STEPS set "VICTORY_CARD_STEPS=2"
if not defined VICTORY_INDIRECT_BATCH set "VICTORY_INDIRECT_BATCH=2"
if not defined VICTORY_MAP_THREADS set "VICTORY_MAP_THREADS=1"
if not defined VICTORY_CARD_AWAKE set "VICTORY_CARD_AWAKE=1"
if not defined VICTORY_SHOW_AFTER set "VICTORY_SHOW_AFTER=1"
if not defined VICTORY_AMBIENT set "VICTORY_AMBIENT=0.8"
if not defined VICTORY_AMBIENT_AIR set "VICTORY_AMBIENT_AIR=1.5"
if not defined VICTORY_UPLOAD_AHEAD set "VICTORY_UPLOAD_AHEAD=1"
if not defined VICTORY_CARD_BUFFERS_MIN_KB set "VICTORY_CARD_BUFFERS_MIN_KB=64"
if not defined VICTORY_TEXTURE_NO_WAIT set "VICTORY_TEXTURE_NO_WAIT=1"
if not defined VICTORY_LOG if not defined RUST_LOG set "VICTORY_LOG=warn"

if /i "%profile%"=="pareto-residency" goto :pareto
goto :rtx3080


:pareto
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-pareto"
if not defined VICTORY_JOIN_PARTS set "VICTORY_JOIN_PARTS=8"
if not defined VICTORY_LEVELS_ON_DEMAND set "VICTORY_LEVELS_ON_DEMAND=1"
"%runner%" run "%VICTORY_GAME_DIR%" --console series-s --execute
exit /b %errorlevel%

:rtx3080
rem RTX 3080 12 GB + 5950X 32t + 32 GB RAM:
rem Series X @ native 1440p (patch), all mips resident (on-demand was worse on 8-12 GB cards),
rem more refresh helpers on 32 threads, foxhound-proven CPU/GPU switches.
rem Cap planning budget ~1 GiB under the 12 GB card (Series X title_memory is 10 GiB —
rem so the layer still has ~1 GiB spare after the console's own ask).
rem 11264 MB (=11 GiB) still counts as the 12 GB band: staging 192 MiB/frame,
rem texspk 1.5x, prefetch soft floor 1 GiB (soft-throttle 224 MiB), ahead MOST
rem 96 MiB, early textures 160 MiB, exact pool 384 MiB, scratch spare 384 MiB.
rem VIEW_BLOCKS + upstream CAPPED_PAIRS=2^14 → ~721k / 703 host blocks (#1779).
rem First run after VIEW_BLOCKS rebuilds cache-rtx3080.
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-rtx3080"
if not defined VICTORY_VRAM_BUDGET_MB set "VICTORY_VRAM_BUDGET_MB=11264"
if not defined VICTORY_CARD_BUFFERS_MB set "VICTORY_CARD_BUFFERS_MB=2560"
if not defined VICTORY_NATIVE_1440P set "VICTORY_NATIVE_1440P=1"
if not defined VICTORY_LEVELS_ON_DEMAND set "VICTORY_LEVELS_ON_DEMAND=0"
if not defined VICTORY_JOIN_PARTS set "VICTORY_JOIN_PARTS=16"
if not defined VICTORY_WIDE_THREADS set "VICTORY_WIDE_THREADS=14"
if not defined VICTORY_PIPELINE_WORKERS set "VICTORY_PIPELINE_WORKERS=14"
if not defined VICTORY_EXACT_POOL_MB set "VICTORY_EXACT_POOL_MB=384"
if not defined VICTORY_RESIDENCY_LIMITED set "VICTORY_RESIDENCY_LIMITED=1"
if not defined VICTORY_WC_NO_BACK set "VICTORY_WC_NO_BACK=1"
if not defined VICTORY_WC_NO_BACK_MIN_KB set "VICTORY_WC_NO_BACK_MIN_KB=1024"
if not defined VICTORY_SOFT_VIEWS set "VICTORY_SOFT_VIEWS=copies"
if not defined VICTORY_TEXTURE_POOL set "VICTORY_TEXTURE_POOL=1"
if not defined VICTORY_POOL_PACK set "VICTORY_POOL_PACK=1"
rem Smaller texture heaps empty sooner on a 12 GB card past its planning line.
if not defined VICTORY_TEXTURE_BLOCK_MB set "VICTORY_TEXTURE_BLOCK_MB=32"
rem Faster away-vacate under VIEW_BLOCKS FULL (default in code is 500 ms @12 GB).
if not defined VICTORY_TEXTURE_AWAY_MS set "VICTORY_TEXTURE_AWAY_MS=500"
if not defined VICTORY_RIPE_BLOCKS set "VICTORY_RIPE_BLOCKS=0"
if not defined VICTORY_TEXTURE_CATCHUP set "VICTORY_TEXTURE_CATCHUP=1"
if not defined VICTORY_TEXTURE_STAGE_MS set "VICTORY_TEXTURE_STAGE_MS=28"
if not defined VICTORY_TEXSPK_PASS_MS set "VICTORY_TEXSPK_PASS_MS=14"
if not defined VICTORY_PASSES_HOT set "VICTORY_PASSES_HOT=1"
if not defined VICTORY_SUBMIT_SPLIT set "VICTORY_SUBMIT_SPLIT=1"
if not defined VICTORY_ASK_FIRST set "VICTORY_ASK_FIRST=1"
if not defined VICTORY_OFF_LINE set "VICTORY_OFF_LINE=1"
if not defined VICTORY_FAULT_UNLOCKED set "VICTORY_FAULT_UNLOCKED=1"
if not defined VICTORY_STORE_BESIDE set "VICTORY_STORE_BESIDE=1"
if not defined VICTORY_GUARD_HOT set "VICTORY_GUARD_HOT=50"
if not defined VICTORY_HEAP_SYNC_FIRST set "VICTORY_HEAP_SYNC_FIRST=1"
if not defined VICTORY_SYNC_IN_PLACE set "VICTORY_SYNC_IN_PLACE=1"
if not defined VICTORY_SPANS_QUICK set "VICTORY_SPANS_QUICK=1"
if not defined VICTORY_SYNC_FINE set "VICTORY_SYNC_FINE=1"
if not defined VICTORY_HEAP_SYNC_AT_SUBMIT set "VICTORY_HEAP_SYNC_AT_SUBMIT=1"
if not defined VICTORY_HELPER_PRIORITY set "VICTORY_HELPER_PRIORITY=1"
if not defined VICTORY_EARLY_DEPTH set "VICTORY_EARLY_DEPTH=1"
if not defined VICTORY_ROOM_REAL set "VICTORY_ROOM_REAL=1"
if not defined VICTORY_PIPELINE_BOOK set "VICTORY_PIPELINE_BOOK=1"
if not defined VICTORY_AMBIENT_SPECULAR set "VICTORY_AMBIENT_SPECULAR=1"
if not defined VICTORY_LEAVE_OUT set "VICTORY_LEAVE_OUT=02384a60fda6f2d0,731a39171b568298"
if not defined VICTORY_PRELUDE_UPLOADS set "VICTORY_PRELUDE_UPLOADS=1"
if not defined VICTORY_SHOW_NEW_LATER set "VICTORY_SHOW_NEW_LATER=1"
if not defined VICTORY_TABLED_REREAD set "VICTORY_TABLED_REREAD=1"
"%runner%" run "%VICTORY_GAME_DIR%" --console series-x --execute
exit /b %errorlevel%
