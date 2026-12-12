@echo off
rem Finds the Godot 4.7.2 console executable. Set GODOT_BIN to override.
rem Tools run without Steam (NullBackend) unless the caller sets NO_STEAM=0 first,
rem so tests and screenshots never touch a real Steam account.
if "%NO_STEAM%"=="" set "NO_STEAM=1"
if not "%GODOT_BIN%"=="" goto check
set "GODOT_BIN=%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe"
:check
if exist "%GODOT_BIN%" exit /b 0
echo Godot not found at "%GODOT_BIN%".
echo Set GODOT_BIN to the Godot 4.7.2 console executable (standard build, not .NET).
exit /b 1
