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
check (([IO.File]::ReadAllText($ini) -match 'ig.Bots.Backfill=1') -and (Test-Path "$base/ue4ss/UE4SS.dll") -and ([IO.File]::ReadAllText("$base/ue4ss/Mods/CanalProbe/scripts/main.lua") -match 'Loaded v1.54')) 'clean install'
$bridge="ue4ss/Mods/CanalProbe/scripts/RevivalStick.dll"
check (Test-Path "$base/ue4ss/Mods/CanalProbe/scripts/Haze.png") "haze texture installed"
$rock="ue4ss/Mods/CanalProbe/scripts/Rock.png"
check (Test-Path "$base/$rock") "clean rock"
[IO.File]::Delete("$base/$rock")
$crater="ue4ss/Mods/CanalProbe/scripts/Crater.png"
check (Test-Path "$base/$crater") "clean crater"
[IO.File]::Delete("$base/$crater")
check (Test-Path "$base/$bridge") 'clean stick bridge'
[IO.File]::Delete("$base/$bridge")
$mods="$base/ue4ss/Mods/mods.txt"
[IO.File]::WriteAllText($mods,"OtherMod : 1`nCanalProbe : 0`n")
[IO.File]::WriteAllText($ini,"[SystemSettings]`nOther=abc`nig.UseMatchmakingTeams=1`n",[Text.Encoding]::Unicode)
$legacy=@("$base/Revival-Forge-Station.txt")
foreach($leaf in @('ForgeInput.dll','ForgePanel.png','ForgeFocus.png','ForgeField.png','ForgeButton.png')){
 $legacy+="$base/ue4ss/Mods/CanalProbe/scripts/$leaf"
}
foreach($path in $legacy){[IO.File]::WriteAllText($path,"old")}
[IO.File]::WriteAllText("$base/Revival-Forge-1.lmap","my layout")
InstallRevival $base $root $src
InstallRevival $base $root $src
foreach($path in $legacy){check (!(Test-Path $path)) "removed $path"}
check ([IO.File]::ReadAllText("$base/Revival-Forge-1.lmap") -eq 'my layout') "saved map retained"
check (![IO.File]::ReadAllText("$base/ue4ss/Mods/CanalProbe/scripts/main.lua").Contains('tri.forge')) "editor removed"
check ((Get-FileHash "$base/$bridge").Hash -eq (Get-FileHash "$src/$bridge").Hash) 'upgrade stick bridge'
check ((Get-FileHash "$base/$crater").Hash -eq (Get-FileHash "$src/$crater").Hash) "upgrade crater"
check ((Get-FileHash "$base/$rock").Hash -eq (Get-FileHash "$src/$rock").Hash) "upgrade rock"
check ([IO.File]::ReadAllText($mods) -eq "CanalProbe : 1`r`nOtherMod : 1`n") 'repeat install'
check ([IO.File]::ReadAllText($ini) -eq "[SystemSettings]`nig.Bots.Backfill=1`nig.UseMatchmakingTeams=0`nOther=abc`n") 'UTF16 existing settings'
check (@(Get-ChildItem "$base/RevivalBackup-*/Engine.ini").Count -eq 2) 'backups'
$lua="ue4ss/Mods/CanalProbe/scripts/main.lua"
InstallRevival $base $root $src $false $true $false
check (!(Test-Path "$base/$bridge") -and !([IO.File]::ReadAllText("$base/$lua").Contains('RevivalStick.dll'))) 'remove hold on upgrade'
InstallRevival $base $root $src $true
check ((Test-Path "$base/$bridge") -and [IO.File]::ReadAllText("$base/$lua").Contains('RevivalStick.dll')) 'restore hold'
$plain="$root/plain"
[void][IO.Directory]::CreateDirectory($plain)
[IO.File]::WriteAllText("$plain/Firestorm-Win64-Shipping.exe",'dummy')
InstallRevival $plain $plain $src $false $true $false
check (!(Test-Path "$plain/$bridge") -and (Test-Path "$plain/$lua")) 'clean original controls'
$dir=Join-Path $base '../../Config/SteamVRBindings'
[void][IO.Directory]::CreateDirectory($dir)
[IO.File]::WriteAllText((Join-Path $dir 'knuckles.json'),'{"controller_type":"knuckles","bindings":{"/actions/main":{"sources":[{"path":"/user/hand/left/input/thumbstick","inputs":{"position":{"output":"/actions/main/in/wrong"}}},{"path":"/user/hand/right/input/thumbstick","inputs":{"position":{"output":"/actions/main/in/custom_axis2d"}}}]}}}')
foreach($h in @($true,$false)){
 foreach($s in @($true,$false)){
  foreach($j in @($true,$false)){
  InstallRevival $base $root $src $h $s $j
  check ((Test-Path "$base/RevivalJump.ini") -eq $j) 'jump binding install/remove'
  if($j){check ([IO.File]::ReadAllText("$base/RevivalJump.ini").Contains('Axis=/actions/main/in/custom_axis2d')) 'Index binding lookup'}
  $body=[IO.File]::ReadAllText("$base/$lua")
  check (($body.Contains('Slide start speed=') -eq $s) -and ((Test-Path "$base/$bridge") -eq ($h -or $j)) -and ($body.Contains('RevivalJump') -eq $j) -and ($body.Contains('Hold sprint bridge loaded') -eq $h)) "hold $h slide $s jump $j"
  [IO.File]::WriteAllText("$pwd/config-$h-$s-$j.lua",$body)
  }
 }
}
InstallRevival $base $root $src $false $false $false $true
check ([IO.File]::ReadAllText("$base/$lua").Contains("local fx={enabled=true}")) "Camera Shake Effects on"
InstallRevival $base $root $src $true $true $true $false
check ([IO.File]::ReadAllText("$base/$lua").Contains("local fx={enabled=false}")) "Camera Shake Effects off"
$tokens=@("local fx={enabled=","fx.bullets=","fx.blood=","fx.footprints=","fx.blasts=","local api={fog=","local api={harderBots=")
foreach($mask in @(127,0,126,125,123,119,111,95,63,1,2,4,8,16,32,64)){
 $flags=@(0..6 | ForEach-Object { [bool]($mask -band (1 -shl $_)) })
 if($mask -eq 127){InstallRevival $base $root $src}
 else{InstallRevival $base $root $src $true $true $true @flags}
 $code=[IO.File]::ReadAllText("$base/$lua")
 foreach($i in 0..6){
  if(!$code.Contains($tokens[$i]+$flags[$i].ToString().ToLowerInvariant())){throw "Wrong effect $i mask $mask"}
 }
 check $true "Effects mask $mask"
}
$bad="$root/failed"
[void][IO.Directory]::CreateDirectory($bad)
[IO.File]::WriteAllText("$bad/Firestorm-Win64-Shipping.exe",'dummy')
function Get-FileHash($LiteralPath){if($LiteralPath -eq "$bad/dwmapi.dll"){throw 'intentional failure'};Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath $LiteralPath}
try{InstallRevival $bad $bad $src}catch{$err=$_.Exception.Message}
Write-Output $err
check ($err -match 'Installation rolled back' -and !(Test-Path "$bad/ue4ss") -and !(Test-Path "$bad/dwmapi.dll") -and !(Test-Path "$bad/Firestorm/Saved/Config/WindowsClient/Engine.ini")) 'rollback'
Remove-Item -LiteralPath $root -Recurse -Force
