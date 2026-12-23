. ./setup.ps1
function Runtime {}
function check($ok,$msg){if(!$ok){throw $msg};"Passed $msg"}
$root=Join-Path $pwd ('test '+[guid]::NewGuid())
$steam="$root/steam"
$lib="$root/Other Drive"
$base="$lib/steamapps/common/Custom Game/Firestorm/Binaries/Win64"
$ini="$root/Firestorm/Saved/Config/WindowsClient/Engine.ini"
$src="$pwd/payload"
[void][IO.Directory]::CreateDirectory($base)
[void][IO.Directory]::CreateDirectory("$steam/steamapps")
[IO.File]::WriteAllText("$steam/steamapps/libraryfolders.vdf",'"path"  "'+$lib+'"')
[IO.File]::WriteAllText("$lib/steamapps/appmanifest_421190.acf",'"installdir" "Custom Game"')
[IO.File]::WriteAllText("$base/Firestorm-Win64-Shipping.exe",'dummy')
check ((FindGame @($steam)) -eq $base) 'Steam second drive'
[IO.File]::WriteAllText("$base/dwmapi.dll",'existing')
try{InstallRevival $base $root $src}catch{$err=$_.Exception.Message}
check ($err -match 'not overwrite' -and [IO.File]::ReadAllText("$base/dwmapi.dll") -eq 'existing') 'unknown DLL'
[IO.File]::Delete("$base/dwmapi.dll")
InstallRevival $base $root $src
check (([IO.File]::ReadAllText($ini) -match 'ig.Bots.Backfill=1') -and (Test-Path "$base/ue4ss/UE4SS.dll") -and ([IO.File]::ReadAllText("$base/ue4ss/Mods/CanalProbe/scripts/main.lua") -match 'Loaded v0.25')) 'clean install'
$mods="$base/ue4ss/Mods/mods.txt"
[IO.File]::WriteAllText($mods,"OtherMod : 1`nCanalProbe : 0`n")
[IO.File]::WriteAllText($ini,"[SystemSettings]`nOther=abc`nig.UseMatchmakingTeams=1`n",[Text.Encoding]::Unicode)
InstallRevival $base $root $src
InstallRevival $base $root $src
check ([IO.File]::ReadAllText($mods) -eq "CanalProbe : 1`r`nOtherMod : 1`n") 'repeat install'
check ([IO.File]::ReadAllText($ini) -eq "[SystemSettings]`nig.Bots.Backfill=1`nig.UseMatchmakingTeams=0`nOther=abc`n") 'UTF16 existing settings'
check (@(Get-ChildItem "$base/RevivalBackup-*/Engine.ini").Count -eq 2) 'backups'
$bad="$root/failed"
[void][IO.Directory]::CreateDirectory($bad)
[IO.File]::WriteAllText("$bad/Firestorm-Win64-Shipping.exe",'dummy')
function Get-FileHash($LiteralPath){if($LiteralPath -eq "$bad/dwmapi.dll"){throw 'intentional failure'};Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath $LiteralPath}
try{InstallRevival $bad $bad $src}catch{$err=$_.Exception.Message}
Write-Output $err
check ($err -match 'Installation rolled back' -and !(Test-Path "$bad/ue4ss") -and !(Test-Path "$bad/dwmapi.dll") -and !(Test-Path "$bad/Firestorm/Saved/Config/WindowsClient/Engine.ini")) 'rollback'
Remove-Item -LiteralPath $root -Recurse -Force
