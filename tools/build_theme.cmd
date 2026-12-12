@echo off
rem Regenerates src\ui\theme\main_theme.tres from ThemeBuilder. Commit the result.
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
"%GODOT_BIN%" --headless --path . -s res://tools/build_theme.gd
exit /b %ERRORLEVEL%
