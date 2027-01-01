Target amd64-unicode
Unicode true
Name "Larcenauts Revival Mod"
Caption "Larcenauts Revival Mod   |   Offline Play 1.54"
OutFile "Larcenauts-Revival-Mod-v1.54-Setup.exe"
RequestExecutionLevel user
SetCompressor /SOLID lzma
BrandingText "Larcenauts Revival Mod    /    Windows x64"
VIProductVersion "1.54.0.0"
VIAddVersionKey "ProductName" "Larcenauts Revival Mod"
VIAddVersionKey "FileDescription" "Larcenauts Revival Mod Setup"
VIAddVersionKey "FileVersion" "1.54.0.0"
VIAddVersionKey "LegalCopyright" "UE4SS distributed under the MIT license."
Page components
ComponentText "Select movement, bot behavior and visual effects. All options start enabled. Clear any option to turn it off. Scroll to see all options."
Page instfiles
AutoCloseWindow true
ShowInstDetails nevershow
Section "Larcenauts Revival Mod (required)"
 SectionIn RO
 SectionGetFlags 1 $2
 IntOp $2 $2 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_SPRINT", w "$2") i.r0'
 SectionGetFlags 2 $3
 IntOp $3 $3 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_SLIDE", w "$3") i.r0'
 SectionGetFlags 3 $4
 IntOp $4 $4 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_JUMP", w "$4") i.r0'
 SectionGetFlags 4 $5
 IntOp $5 $5 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_SHAKE", w "$5") i.r0'
 SectionGetFlags 5 $6
 IntOp $6 $6 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_BULLETS", w "$6") i.r0'
 SectionGetFlags 6 $6
 IntOp $6 $6 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_BLOOD", w "$6") i.r0'
 SectionGetFlags 7 $6
 IntOp $6 $6 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_FOOTPRINTS", w "$6") i.r0'
 SectionGetFlags 8 $6
 IntOp $6 $6 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_BLASTS", w "$6") i.r0'
 SectionGetFlags 9 $6
 IntOp $6 $6 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_FOG", w "$6") i.r0'
 SectionGetFlags 10 $6
 IntOp $6 $6 & 1
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_HARDERBOTS", w "$6") i.r0'
 InitPluginsDir
 SetOutPath "$PLUGINSDIR"
 DetailPrint "Preparing Larcenauts Revival Mod and UE4SS..."
 File setup.ps1
 File run.ps1
 SetOutPath "$PLUGINSDIR\payload"
 File /r "payload\*.*"
 SetOutPath "$PLUGINSDIR"
 System::Call 'kernel32::SetEnvironmentVariableW(w "REVIVAL_TEMP", w "$PLUGINSDIR") i.r0'
 DetailPrint "Detecting Steam, checking prerequisites and installing offline play..."
 nsExec::ExecToStack '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -Command "& ([scriptblock]::Create([IO.File]::ReadAllText((Join-Path $$env:REVIVAL_TEMP $\'run.ps1$\'))))"'
 Pop $0
 Pop $1
 StrCmp $0 "0" success
 StrCmp $0 "2" cancelled
 MessageBox MB_ICONSTOP|MB_OK "Setup could not finish.$\r$\n$\r$\n$1$\r$\n$\r$\nCheck that Windows PowerShell is available and the game folder is writable."
 SetErrorLevel 1
 Goto end
 cancelled:
 SetErrorLevel 2
 Goto end
 success:
 MessageBox MB_ICONINFORMATION|MB_OK "Larcenauts Revival Mod v1.54 installed.$\r$\n$\r$\n$1$\r$\nLaunch Larcenauts in Steam. Select a mode at the lobby terminal."
 end:
SectionEnd

Section "Hold To Sprint Replaces Toggle Sprint (Standard Option)"
SectionEnd

Section "Slide When Crouching During Sprint"
SectionEnd

Section "Jump With Right Stick Up"
SectionEnd

Section "Camera Shake Effects"
SectionEnd

Section "Infinite Bullet Holes"
SectionEnd

Section "Infinite Blood Decals"
SectionEnd

Section "Infinite Footprints"
SectionEnd

Section "Enhanced Explosion Blasts"
SectionEnd

Section "Battle Fog Effect"
SectionEnd

Section "Harder Bots"
SectionEnd
