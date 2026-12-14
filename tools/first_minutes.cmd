@echo off
rem The first minutes of a new player who rows badly, as a picture book in out\first\.
rem   tools\first_minutes.cmd [WxH] [language] [minutes]
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "SIZE=%~1"
if "%SIZE%"=="" set "SIZE=1920x1080"
set "LANG=%~2"
if "%LANG%"=="" set "LANG=en"
set "MINUTES=%~3"
if "%MINUTES%"=="" set "MINUTES=7"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --first=%MINUTES% --speed=3 --album=6 --lang=%LANG%
exit /b %ERRORLEVEL%
