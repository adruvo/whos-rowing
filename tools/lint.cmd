@echo off
rem Format check, lint and type check. Needs: pip install "gdtoolkit==4.5.0"
rem   tools\lint.cmd          check only
rem   tools\lint.cmd --fix    reformat files in place first
setlocal
cd /d "%~dp0.."
set PYTHONUTF8=1
if /i "%~1"=="--fix" gdformat src test tools
gdformat --check src test tools || exit /b 1
gdlint src test tools || exit /b 1
call "%~dp0_godot.cmd" || exit /b 1
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
rem Compiles every script; untyped and unsafe code are errors (see project.godot).
"%GODOT_BIN%" --headless --path . -s res://tools/check_scripts.gd || exit /b 1
echo Lint OK
