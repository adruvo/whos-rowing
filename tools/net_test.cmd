@echo off
rem Network test on localhost with real processes: a host and 1 to 3 guests of the real
rem game play a demo voyage by script, then net_compare checks what they saw.
rem   tools\net_test.cmd                        windowed, screenshots in out\host, out\guest1
rem   tools\net_test.cmd --headless             without windows (as CI does)
rem   tools\net_test.cmd --headless 1           real time (speed 1) for honest numbers
rem   tools\net_test.cmd --headless 1 3 120 20 2   3 guests, 120 ms round trip, 20 ms
rem                                             jitter, 2 percent of the packets lost
rem   tools\net_test.cmd --headless 4 3 120 20 2 5 3   the same on leg 4 of river 6 only
rem Exit code 0 = everybody finished the voyage, saw own input at once and agrees.
setlocal enabledelayedexpansion
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "MODE=%~1"
set "SPEED=%~2"
if "%SPEED%"=="" set "SPEED=4"
set "GUESTS=%~3"
if "%GUESTS%"=="" set "GUESTS=1"
set "DELAY=%~4"
if "%DELAY%"=="" set "DELAY=0"
set "JITTER=%~5"
if "%JITTER%"=="" set "JITTER=0"
set "LOSS=%~6"
if "%LOSS%"=="" set "LOSS=0"
set "RIVER=%~7"
set "LEG=%~8"
set "PORT=24699"
set /a CREW=GUESTS+1
rem NET_FULL=1: all four legs of the river instead of the two of the demo.
set "SHORT=--demo"
if not "%NET_FULL%"=="" set "SHORT="
set "LINE=%SHORT% --speed=%SPEED% --port=%PORT% --crew=%CREW% --delay=%DELAY% --jitter=%JITTER% --loss=%LOSS%"
if not "%RIVER%"=="" set "LINE=%LINE% --river=%RIVER%"
if not "%LEG%"=="" set "LINE=%LINE% --leg=%LEG%"
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
if not exist out mkdir out
del /q out\host.log out\guest*.log out\host\track.csv out\guest1\track.csv out\guest2\track.csv out\guest3\track.csv >nul 2>&1
start "whos-rowing host" /b "%GODOT_BIN%" %MODE% --path . --resolution 1280x800 --position 0,40 -- --netplay=host %LINE% > out\host.log 2>&1
for /l %%g in (2,1,%GUESTS%) do (
    start "whos-rowing guest %%g" /b "%GODOT_BIN%" %MODE% --path . --resolution 1280x800 --position 320,80 -- --netplay=guest%%g %LINE% > out\guest%%g.log 2>&1
)
"%GODOT_BIN%" %MODE% --path . --resolution 1280x800 --position 640,120 -- --netplay=guest1 %LINE% > out\guest1.log 2>&1
set "FIRST=%ERRORLEVEL%"
rem The others need a few seconds more.
for %%r in (host guest2 guest3) do if exist out\%%r.log call :wait_for %%r
ping -n 3 127.0.0.1 >nul
findstr /c:"NET " /c:"FRAMES" /c:"AUTOPLAY" /c:"SCRIPT ERROR" out\host.log out\guest*.log
if not "%FIRST%"=="0" (
    echo Guest 1 failed with exit code %FIRST%
    exit /b 1
)
for %%r in (host guest2 guest3) do if exist out\%%r.log (
    findstr /c:"AUTOPLAY OK (%%r)" out\%%r.log >nul 2>&1 || exit /b 1
)
"%GODOT_BIN%" --headless --path . -s res://tools/net_compare.gd -- %GUESTS% %DELAY% %JITTER%
exit /b %ERRORLEVEL%

:wait_for
findstr /c:"AUTOPLAY OK (%1)" /c:"AUTOPLAY FAIL" out\%1.log >nul 2>&1
if not errorlevel 1 exit /b 0
ping -n 2 127.0.0.1 >nul
goto wait_for
