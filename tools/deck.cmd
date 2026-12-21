@echo off
rem A Steam Deck evening with the pad only, checks of focus, reach, text and prompts.
rem Pictures in out\deck_<scenario>\. Opens a window.
rem   tools\deck.cmd [WxH] [evening|menus|fresh] [--lang=sk]
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "SIZE=%~1"
if "%SIZE%"=="" set "SIZE=1280x800"
set "SCENARIO=%~2"
if "%SCENARIO%"=="" set "SCENARIO=evening"
set "REST="
for /f "tokens=2,*" %%a in ("%*") do set "REST=%%b"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --deck=%SCENARIO% %REST%
exit /b %ERRORLEVEL%
