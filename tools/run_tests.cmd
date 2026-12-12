@echo off
rem Runs the gdUnit4 tests. Exit code 0 = all passed, 100 = failures, 101 = warnings.
rem   tools\run_tests.cmd                    all tests, in a real window
rem   tools\run_tests.cmd --headless         all tests without a window (as CI does)
rem   tools\run_tests.cmd res://test/unit    one folder or one file (may follow --headless)
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1

set "MODE="
if /i "%~1"=="--headless" (
    set "MODE=--headless"
    shift
)
set "TARGET=%~1"
if "%TARGET%"=="" set "TARGET=res://test"

rem Refresh the class cache and imports so new scripts and assets are known.
"%GODOT_BIN%" --headless --path . --import >nul 2>&1

if "%MODE%"=="--headless" (
    "%GODOT_BIN%" --headless --path . -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a %TARGET% -c --ignoreHeadlessMode
) else (
    "%GODOT_BIN%" --path . -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a %TARGET% -c
)
set "RESULT=%ERRORLEVEL%"
echo Tests finished with exit code %RESULT%
exit /b %RESULT%
