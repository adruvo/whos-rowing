@echo off
rem Exports release builds into build\. Needs the Godot 4.7.2 export templates.
rem   tools\export.cmd           Windows + Linux full game
rem   tools\export.cmd demo      Windows + Linux demo (feature tag "demo")
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
rem Steam builds need the GodotSteam binaries. Without them the export still works, on NullBackend.
call "%~dp0fetch_godotsteam.cmd" || echo WARNING: exporting without GodotSteam.
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
rem Godot keeps converted scenes from earlier exports. One of them still had the old id of a script
rem and put the wrong one behind the menu, so every export converts them afresh.
if exist .godot\exported rmdir /s /q .godot\exported
if /i "%~1"=="demo" goto demo

if not exist build\windows mkdir build\windows
if not exist build\linux mkdir build\linux
"%GODOT_BIN%" --headless --path . --export-release "Windows Desktop" build/windows/WhosRowing.exe || exit /b 1
"%GODOT_BIN%" --headless --path . --export-release "Linux" build/linux/WhosRowing.x86_64 || exit /b 1
if not exist build\windows\WhosRowing.exe exit /b 1
if not exist build\linux\WhosRowing.x86_64 exit /b 1
call :starts build\windows WhosRowing.pck || exit /b 1
echo Export OK: build\windows and build\linux
exit /b 0

:demo
if not exist build\windows-demo mkdir build\windows-demo
if not exist build\linux-demo mkdir build\linux-demo
"%GODOT_BIN%" --headless --path . --export-release "Windows Desktop Demo" build/windows-demo/WhosRowingDemo.exe || exit /b 1
"%GODOT_BIN%" --headless --path . --export-release "Linux Demo" build/linux-demo/WhosRowingDemo.x86_64 || exit /b 1
if not exist build\windows-demo\WhosRowingDemo.exe exit /b 1
if not exist build\linux-demo\WhosRowingDemo.x86_64 exit /b 1
call :starts build\windows-demo WhosRowingDemo.pck || exit /b 1
echo Export OK: build\windows-demo and build\linux-demo
exit /b 0

rem The exported data opens its menu and the river behind it, without a script error. The debug engine
rem plays it, because a release build does not print errors. The log goes to build\start_check.log.
:starts
pushd %1
"%GODOT_BIN%" --headless --main-pack %2 --quit-after 900 -- --boot-clock > ..\start_check.log 2>&1
popd
findstr /c:"SCRIPT ERROR" build\start_check.log && exit /b 1
findstr /c:"menu drawn and awake" build\start_check.log >nul || (echo The exported menu did not open.& exit /b 1)
findstr /c:"live river" build\start_check.log >nul || (echo The river behind the exported menu did not come.& exit /b 1)
exit /b 0
