@echo off
rem Scripted tours of what a returning player sees, screenshots in out\<tour>\. Opens a window.
rem   tools\tour.cmd 1280x800 progress
rem Further arguments go to the game, for example: --speed=6
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "SIZE=%~1"
if "%SIZE%"=="" set "SIZE=1920x1080"
set "SCENARIO=%~2"
if "%SCENARIO%"=="" set "SCENARIO=progress"
rem Everything after the second argument, as typed (cmd would split --speed=6 at the =).
set "REST="
for /f "tokens=2,*" %%a in ("%*") do set "REST=%%b"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --tour=%SCENARIO% %REST%
exit /b %ERRORLEVEL%
