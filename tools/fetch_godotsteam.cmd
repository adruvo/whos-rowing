@echo off
rem Downloads the GodotSteam GDExtension binaries into addons\godotsteam.
rem They are not in git: the archive holds Valve's Steamworks redistributables
rem (steam_api64.dll, libsteam_api.so), see docs\steam-integration.md.
rem   tools\fetch_godotsteam.cmd           download when missing
rem   tools\fetch_godotsteam.cmd --force   download again
rem Version and checksum are shared with tools/fetch_godotsteam.sh (CI). Keep them equal.
setlocal
cd /d "%~dp0.."
set "GS_VERSION=4.24"
set "GS_SHA256=d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7"
set "GS_URL=https://codeberg.org/godotsteam/godotsteam/releases/download/v%GS_VERSION%-gde/godotsteam-%GS_VERSION%-gdextension-plugin-4.4.zip"
set "GS_DIR=addons\godotsteam"
set "GS_TMP=%TEMP%\godotsteam-fetch-%RANDOM%"

if /i "%~1"=="--force" goto download
if exist "%GS_DIR%\win64\steam_api64.dll" if exist "%GS_DIR%\linux64\libsteam_api.so" (
    echo GodotSteam %GS_VERSION% binaries already present. Use --force to download again.
    exit /b 0
)

:download
mkdir "%GS_TMP%" || exit /b 1
echo Downloading GodotSteam %GS_VERSION% ...
curl -fsSL -o "%GS_TMP%\godotsteam.zip" "%GS_URL%" || goto fail
set "GS_ACTUAL="
for /f "skip=1 tokens=*" %%h in ('certutil -hashfile "%GS_TMP%\godotsteam.zip" SHA256') do (
    if not defined GS_ACTUAL set "GS_ACTUAL=%%h"
)
set "GS_ACTUAL=%GS_ACTUAL: =%"
if /i not "%GS_ACTUAL%"=="%GS_SHA256%" (
    echo Checksum mismatch. Expected %GS_SHA256%, got %GS_ACTUAL%.
    goto fail
)
"%SystemRoot%\System32\tar.exe" -xf "%GS_TMP%\godotsteam.zip" -C "%GS_TMP%" addons/godotsteam/win64 addons/godotsteam/linux64 || goto fail
if not exist "%GS_DIR%\win64" mkdir "%GS_DIR%\win64"
if not exist "%GS_DIR%\linux64" mkdir "%GS_DIR%\linux64"
copy /y "%GS_TMP%\addons\godotsteam\win64\*" "%GS_DIR%\win64\" >nul || goto fail
copy /y "%GS_TMP%\addons\godotsteam\linux64\*" "%GS_DIR%\linux64\" >nul || goto fail
rmdir /s /q "%GS_TMP%"
echo GodotSteam %GS_VERSION% binaries are in %GS_DIR%\win64 and %GS_DIR%\linux64
exit /b 0

:fail
rmdir /s /q "%GS_TMP%" 2>nul
echo Fetching GodotSteam failed. The game still runs, on the local NullBackend.
exit /b 1
