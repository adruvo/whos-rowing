@echo off
rem Draws the app icon (tools\icon_art.gd) into assets\icon. Opens a window for a moment.
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
"%GODOT_BIN%" --path . --resolution 320x320 -s res://tools/build_icon.gd
exit /b %ERRORLEVEL%
