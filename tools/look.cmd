@echo off
rem The same moments of every river, to compare two builds. Pictures in out\look_<what>\.
rem   tools\look.cmd [WxH] [all|0,4|seq|panels]
rem Further arguments go to the game, for example: --speed=6 --out=_before --quality=0
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "SIZE=%~1"
if "%SIZE%"=="" set "SIZE=1920x1080"
set "WHAT=%~2"
if "%WHAT%"=="" set "WHAT=all"
set "REST="
for /f "tokens=2,*" %%a in ("%*") do set "REST=%%b"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --look=%WHAT% %REST%
exit /b %ERRORLEVEL%
