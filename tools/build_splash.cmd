@echo off
rem Takes the pictures of the start (tools\build_splash.gd) into assets\icon and assets\art.
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
"%GODOT_BIN%" --path . --resolution 1920x1080 -- --splash %*
exit /b %ERRORLEVEL%
