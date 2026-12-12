@echo off
rem Scripted visual playtest with screenshots in out\<scenario>\. Opens a real window.
rem   tools\autoplay.cmd                    full tour at 1920x1080
rem   tools\autoplay.cmd 1280x800           Steam Deck size (any WxH works)
rem   tools\autoplay.cmd 1920x1080 peek     a quick look at one leg
rem Further arguments go to the game, for example: --demo --speed=6 --river=2 --leg=3
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "SIZE=%~1"
if "%SIZE%"=="" set "SIZE=1920x1080"
set "SCENARIO=%~2"
if "%SCENARIO%"=="" set "SCENARIO=smoke"
rem Everything after the second argument, as typed (cmd would split --speed=6 at the =).
set "REST="
for /f "tokens=2,*" %%a in ("%*") do set "REST=%%b"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --autoplay=%SCENARIO% %REST%
exit /b %ERRORLEVEL%
