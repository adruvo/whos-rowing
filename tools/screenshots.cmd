@echo off
rem Captures the smoke walk at the three reference sizes into out\screens\<size>\.
setlocal
cd /d "%~dp0.."
for %%S in (1920x1080 1280x800 2560x1080) do (
    call "%~dp0autoplay.cmd" %%S || exit /b 1
    if exist "out\screens\%%S" rmdir /s /q "out\screens\%%S"
    if not exist "out\screens" mkdir "out\screens"
    move "out\smoke" "out\screens\%%S" >nul
)
echo Screenshots are in out\screens
