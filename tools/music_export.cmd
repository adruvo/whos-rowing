@echo off
rem Renders the music into out\music: WAV files to listen to, spectrograms, loudness numbers.
rem   tools\music_export.cmd            every theme
rem   tools\music_export.cmd tunnels    one theme by id
setlocal
call "%~dp0_godot.cmd" || exit /b 1
cd /d "%~dp0.."
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --headless --path . -s res://tools/music_export.gd -- %*
exit /b %ERRORLEVEL%
