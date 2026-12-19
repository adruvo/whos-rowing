@echo off
rem Crew trouble test with real processes on localhost: a guest that crashes and comes back
rem with its save, a late guest, a cut line, an old version, a kicked player, the host
rem leaving. Takes about two minutes.
rem   tools\net_trouble.cmd                 perfect line
rem   tools\net_trouble.cmd 120 20 2        120 ms round trip, 20 ms jitter, 2 percent loss
rem   tools\net_trouble.cmd 120 20 2 "" 5   the same on the last river (port, river)
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "NO_STEAM=1"
if not exist out mkdir out
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --headless --path . -s res://tools/net_trouble_run.gd -- %*
exit /b %ERRORLEVEL%
