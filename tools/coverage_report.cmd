@echo off
rem Lists src classes and whether a test references them. Fails under 100 percent.
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
"%GODOT_BIN%" --headless --path . -s res://tools/coverage_report.gd
exit /b %ERRORLEVEL%
