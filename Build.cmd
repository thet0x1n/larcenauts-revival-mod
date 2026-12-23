@echo off
setlocal
pushd "%~dp0" || exit /b 1
set "COMPILER="
for %%F in (makensis.exe) do set "COMPILER=%%~$PATH:F"
if not defined COMPILER if exist "%ProgramFiles(x86)%\NSIS\makensis.exe" set "COMPILER=%ProgramFiles(x86)%\NSIS\makensis.exe"
if not defined COMPILER if exist "%ProgramFiles%\NSIS\makensis.exe" set "COMPILER=%ProgramFiles%\NSIS\makensis.exe"
if not defined COMPILER (
 echo Install NSIS 3.11 with AMD64 target support or add makensis.exe to PATH.
 popd
 pause
 exit /b 1
)
"%COMPILER%" "revival.nsi"
set "RESULT=%ERRORLEVEL%"
if "%RESULT%"=="0" echo Created Larcenauts-Revival-Mod-v0.23-Setup.exe beside Build.cmd
popd
pause
exit /b %RESULT%
