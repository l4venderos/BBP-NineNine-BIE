@echo off
setlocal EnableExtensions EnableDelayedExpansion
title BBP NINENINE Any Date - build and install
cd /d "%~dp0"

fltmc >nul 2>&1
if errorlevel 1 goto :elevate
goto :start

:elevate
echo Administrator rights are needed to write into the game folder.
echo A Windows prompt will appear - click Yes.
set "SELF=%~f0"
powershell -NoProfile -Command "Start-Process -FilePath '!SELF:'=''!' -Verb RunAs"
exit /b

:start
echo ==================================================
echo   BBP NINENINE Any Date - build and install
echo ==================================================
echo.

set "DATA="
set "GAME="
call :finddata "%~dp0."
if not defined DATA call :finddata "%~dp0.."
if defined DATA goto :found
echo Could not find your Baldi's Basics Plus folder automatically.
echo Tip: put this whole folder INSIDE the Baldi's Basics Plus folder, next to BALDI.exe.
set "INPUT="
set /p "INPUT=Paste the full path to your BB+ folder: "
set "INPUT=%INPUT:"=%"
call :finddata "%INPUT%"
if defined DATA goto :found
echo ERROR: that folder has no *_Data\Managed\UnityEngine.dll - is it the BB+ folder?
pause
exit /b 1

:found
echo Game folder: %GAME%
echo Data folder: %DATA%
echo.
set "MAN=%DATA%\Managed"

rem ---------- BepInEx ----------
if exist "%GAME%\BepInEx\core\BepInEx.dll" goto :bepok
echo [1/3] BepInEx not found - downloading it...
for %%D in ("%DATA%") do set "DNAME=%%~nxD"
set "DNAME=!DNAME:_Data=!"
set "EXE=%GAME%\!DNAME!.exe"
set "EXEP=!EXE:'=''!"
set "GAMEP=!GAME:'=''!"
set "ARCH=x64"
if exist "%EXE%" powershell -NoProfile -Command "$b=[IO.File]::ReadAllBytes('!EXEP!');$o=[BitConverter]::ToInt32($b,0x3C);if([BitConverter]::ToUInt16($b,$o+4) -eq 0x14c){exit 86}else{exit 64}"
if errorlevel 86 set "ARCH=x86"
echo       Detected game architecture: %ARCH%
set "BEPVER=5.4.23.2"
set "BEPZIP=%TEMP%\BepInEx_win_%ARCH%_%BEPVER%.zip"
set "BEPURL=https://github.com/BepInEx/BepInEx/releases/download/v%BEPVER%/BepInEx_win_%ARCH%_%BEPVER%.zip"
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $ProgressPreference='SilentlyContinue'; Invoke-WebRequest -UseBasicParsing -Uri '%BEPURL%' -OutFile '%BEPZIP%'"
if errorlevel 1 goto :dlfail
powershell -NoProfile -ExecutionPolicy Bypass -Command "Expand-Archive -LiteralPath '%BEPZIP%' -DestinationPath '!GAMEP!' -Force"
if errorlevel 1 goto :dlfail
del "%BEPZIP%" >nul 2>&1
echo       BepInEx %BEPVER% installed.
goto :compile

:bepok
echo [1/3] BepInEx already installed - skipping download.

:compile
echo.
echo [2/3] Compiling the plugin...
set "CSC="
if exist "%windir%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" set "CSC=%windir%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not defined CSC if exist "%windir%\Microsoft.NET\Framework\v4.0.30319\csc.exe" set "CSC=%windir%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not defined CSC goto :nocsc
echo       Compiler: %CSC%

if not exist "%GAME%\BepInEx\plugins" mkdir "%GAME%\BepInEx\plugins"
set "OUT=%TEMP%\BBPNN_build"
if not exist "%OUT%" mkdir "%OUT%"
del /q "%OUT%\*" >nul 2>&1
set "RSP=%OUT%\build.rsp"
set "LOG=%OUT%\build.log"

echo       Attempt 1 (game libraries)...
call :build 1
if exist "%OUT%\BBPNineNine.dll" goto :install
echo       Attempt 1 failed. Compiler output:
type "%LOG%"
echo.
echo       Attempt 2 (system libraries)...
call :build 0
if exist "%OUT%\BBPNineNine.dll" goto :install
echo.
echo ERROR: compile failed. Compiler output:
echo ----------------------------------------
type "%LOG%"
echo ----------------------------------------
echo Send me the text above. Files are in %OUT%
pause
exit /b 1

:install
echo.
echo [3/3] Installing plugin...
copy /y "%OUT%\BBPNineNine.dll" "%GAME%\BepInEx\plugins\BBPNineNine.dll"
if errorlevel 1 goto :copyfail
echo.
echo ==================================================
echo  DONE. Start Baldi's Basics Plus 0.7 - see README.txt.
echo  Settings appear after first run in:
echo  %GAME%\BepInEx\config\local.bbp.nineninedate.cfg
echo ==================================================
pause
exit /b 0

:dlfail
echo.
echo ERROR: BepInEx download/extract failed. Download this and extract it into the game folder:
echo   %BEPURL%
echo then run compile.bat again.
pause
exit /b 1

:nocsc
echo ERROR: csc.exe not found. Install the .NET Framework 4.x or Visual Studio Build Tools.
pause
exit /b 1

:copyfail
echo.
echo ERROR: could not copy the plugin into the game folder (see message above).
pause
exit /b 1

:finddata
set "TRY=%~f1"
for /d %%D in ("%TRY%\*_Data") do if exist "%%~fD\Managed\UnityEngine.dll" set "DATA=%%~fD" & set "GAME=!TRY!"
exit /b 0

:addlib
if exist "%MAN%\%~1.dll" >> "%RSP%" echo /r:"%MAN%\%~1.dll"
exit /b 0

:build
> "%RSP%" echo /nologo
>> "%RSP%" echo /target:library
>> "%RSP%" echo /optimize+
>> "%RSP%" echo /nowarn:618,612,1701,1702
>> "%RSP%" echo /out:"%OUT%\BBPNineNine.dll"
if "%~1"=="1" >> "%RSP%" echo /nostdlib+
if "%~1"=="1" call :addlib mscorlib
if "%~1"=="1" call :addlib System
if "%~1"=="1" call :addlib System.Core
if "%~1"=="1" call :addlib netstandard
for %%C in ("%GAME%\BepInEx\core\*.dll") do if /i not "%%~nxC"=="0Harmony20.dll" >> "%RSP%" echo /r:"%%~fC"
for %%F in ("%MAN%\UnityEngine*.dll") do >> "%RSP%" echo /r:"%%~fF"
>> "%RSP%" echo "%~dp0src\NineNine.cs"
pushd "%OUT%"
"%CSC%" @build.rsp > "%LOG%" 2>&1
popd
exit /b 0
