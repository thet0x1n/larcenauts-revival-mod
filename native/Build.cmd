@echo off
setlocal
pushd "%~dp0"
rem Run from the Visual Studio x64 Native Tools Command Prompt.
cl /nologo /O2 /GS- /LD Stick.c /link /NODEFAULTLIB /NOENTRY /MACHINE:X64 /DEF:Stick.def kernel32.lib /OUT:..\payload\ue4ss\Mods\CanalProbe\scripts\RevivalStick.dll
set "RESULT=%ERRORLEVEL%"
popd
exit /b %RESULT%
