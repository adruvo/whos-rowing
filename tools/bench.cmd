@echo off
rem Performance bench of the real game (busiest leg, vsync off). Prints frame times.
rem   tools\bench.cmd [frames] [WxH] [--river=N] [--quality=0]      default 600 frames at 1920x1080
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "COUNT=%~1"
if "%COUNT%"=="" set "COUNT=600"
set "SIZE=%~2"
if "%SIZE%"=="" set "SIZE=1920x1080"
set "REST="
for /f "tokens=2,*" %%a in ("%*") do set "REST=%%b"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --bench=%COUNT% %REST%
exit /b %ERRORLEVEL%
