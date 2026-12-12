@echo off
rem Real Steam check of the game's own Host button (not part of CI).
rem Needs: Steam running and logged in, tools\fetch_godotsteam.cmd done once.
rem Opens the game, presses Play with friends > Host and requires a real Steam lobby on
rem GameConfig.STEAM_APP_ID with the game session hosted on its peer, tries the invite
rem dialog and leaves the lobby. Writes no stats, prints no ids or names.
setlocal
cd /d "%~dp0.."
set "NO_STEAM=0"
call "%~dp0_godot.cmd" || exit /b 1
call "%~dp0fetch_godotsteam.cmd" || exit /b 1
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --path . --resolution 1280x800 -- --autoplay=steam
exit /b %ERRORLEVEL%
