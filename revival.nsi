Target amd64-unicode
Unicode true
Name "Larcenauts Revival Mod"
Caption "Larcenauts Revival Mod   |   Setup 0.72"
OutFile "Larcenauts-Revival-Mod-v0.72-Setup.exe"
RequestExecutionLevel user
SetCompressor /SOLID lzma
BrandingText "Larcenauts Revival Mod    /    Windows x64"
VIProductVersion "0.72.0.0"
VIAddVersionKey "ProductName" "Larcenauts Revival Mod"
VIAddVersionKey "FileDescription" "Larcenauts Revival Mod Setup"
VIAddVersionKey "FileVersion" "0.72.0.0"
VIAddVersionKey "LegalCopyright" "UE4SS distributed under the MIT license."
Page components
ComponentText "Select movement options. Sliding works with toggle or hold sprint. Clear any option to remove it from an existing installation."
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
 MessageBox MB_ICONINFORMATION|MB_OK "Larcenauts Revival Mod v0.72 installed.$\r$\n$\r$\n$1$\r$\nLaunch Larcenauts in Steam. At the globe, select Play > Offline Mode > Start Game."
 end:
SectionEnd

Section "Hold To Sprint Replaces Toggle Sprint (Standard Option)"
SectionEnd

Section "Slide When Crouching During Sprint"
SectionEnd

Section "Jump With Right Stick Up"
SectionEnd
