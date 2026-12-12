@echo off
rem Two instance network test on localhost: starts a host and a guest of the real game,
rem both play a demo voyage by script, then compares what they saw.
rem   tools\net_test.cmd                 windowed, screenshots in out\host and out\client
rem   tools\net_test.cmd --headless      without windows and screenshots (as CI does)
rem   tools\net_test.cmd "" 1            real time (speed 1) for honest bandwidth numbers
rem Exit code 0 = both finished the voyage and agree on the boat.
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "MODE=%~1"
set "SPEED=%~2"
if "%SPEED%"=="" set "SPEED=4"
set "PORT=24699"
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
if exist out\host\track.csv del out\host\track.csv
if exist out\client\track.csv del out\client\track.csv
if not exist out mkdir out
start "whos-rowing host" /b "%GODOT_BIN%" %MODE% --path . --resolution 1280x800 --position 0,40 -- --netplay=host --demo --speed=%SPEED% --port=%PORT% > out\host.log 2>&1
"%GODOT_BIN%" %MODE% --path . --resolution 1280x800 --position 640,120 -- --netplay=client --demo --port=%PORT% > out\client.log 2>&1
set "CLIENT=%ERRORLEVEL%"
rem The host waits a few seconds after the end before it quits.
:wait_host
findstr /c:"AUTOPLAY OK (host)" /c:"AUTOPLAY FAIL" out\host.log >nul 2>&1
if errorlevel 1 (
    ping -n 2 127.0.0.1 >nul
    goto wait_host
)
ping -n 3 127.0.0.1 >nul
findstr /c:"NET " /c:"FRAMES" /c:"AUTOPLAY" out\host.log out\client.log
if not "%CLIENT%"=="0" (
    echo Guest instance failed with exit code %CLIENT%
    exit /b 1
)
findstr /c:"AUTOPLAY OK (host)" out\host.log >nul 2>&1 || exit /b 1
"%GODOT_BIN%" --headless --path . -s res://tools/net_compare.gd -- %SPEED%
exit /b %ERRORLEVEL%
