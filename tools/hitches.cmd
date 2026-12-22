@echo off
rem Frames over 50 ms from the start of the game to the end of a leg, with what was compiled.
rem   tools\hitches.cmd [river] [WxH] [--quality=0]      default river 3 at 1920x1080
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "NO_STEAM=1"
set "RIVER=%~1"
if "%RIVER%"=="" set "RIVER=3"
set "SIZE=%~2"
if "%SIZE%"=="" set "SIZE=1920x1080"
set "REST="
for /f "tokens=2,*" %%a in ("%*") do set "REST=%%b"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --hitches=%RIVER% %REST%
exit /b %ERRORLEVEL%
