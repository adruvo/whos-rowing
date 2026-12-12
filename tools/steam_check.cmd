@echo off
rem Checks the Steam adapter against the running Steam client (not part of CI).
rem Needs: Steam running and logged in, tools\fetch_godotsteam.cmd done once.
rem Uses GameConfig.STEAM_APP_ID (480 = Spacewar, Valve's public test app). Changes nothing
rem for good, see tools\steam_check.gd. Exit code 0 = every checkable step passed.
setlocal
cd /d "%~dp0.."
set "NO_STEAM=0"
call "%~dp0_godot.cmd" || exit /b 1
call "%~dp0fetch_godotsteam.cmd" || exit /b 1
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --headless --path . -s res://tools/steam_check.gd -- %*
exit /b %ERRORLEVEL%
