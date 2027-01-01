$ErrorActionPreference='Stop'
function FindGame($roots){
 $libraries=@()
 foreach($root in $roots){
  if(!$root){continue}
  $libraries+=$root
  $vdf=Join-Path $root 'steamapps/libraryfolders.vdf'
  if([IO.File]::Exists($vdf)){
   foreach($m in [regex]::Matches([IO.File]::ReadAllText($vdf),'(?im)^\s*"(?:path|\d+)"\s+"([^"]+)"')){
    $libraries+=$m.Groups[1].Value.Replace('\\','\')
   }
  }
 }
 foreach($lib in ($libraries|Select-Object -Unique)){
  if(![IO.Directory]::Exists($lib)){continue}
  $apps=Join-Path $lib 'steamapps'
  $manifest=Join-Path $apps 'appmanifest_421190.acf'
  $folder='Larcenauts'
  if([IO.File]::Exists($manifest) -and [IO.File]::ReadAllText($manifest) -match '"installdir"\s+"([^"\\/]+)"'){$folder=$Matches[1]}
  $dir=Join-Path $apps "common/$folder/Firestorm/Binaries/Win64"
  if([IO.File]::Exists((Join-Path $dir 'Firestorm-Win64-Shipping.exe'))){$dir}
 }
}
function PickGame {
 $steam=(Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
 $machine=(Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath
 $games=@(FindGame @($steam,$machine,"${env:ProgramFiles(x86)}\Steam")|Select-Object -Unique)
 if($games.Count -eq 1){return $games[0]}
 Add-Type -AssemblyName System.Windows.Forms
 $picker=New-Object System.Windows.Forms.OpenFileDialog
 $picker.Title='Select Larcenauts.exe or Firestorm-Win64-Shipping.exe in your Steam installation'
 $picker.Filter='Larcenauts|Larcenauts.exe;Firestorm-Win64-Shipping.exe'
 if($games.Count){$picker.InitialDirectory=$games[0]}
 if($picker.ShowDialog() -ne 'OK'){exit 2}
 $dir=Split-Path -Parent $picker.FileName
 if([IO.Path]::GetFileName($picker.FileName) -eq 'Larcenauts.exe'){$dir=Join-Path $dir 'Firestorm/Binaries/Win64'}
 return $dir
}
function Runtime {
 $sys=[Environment]::SystemDirectory
 $missing=@('msvcp140.dll','msvcp140_atomic_wait.dll','msvcp140_codecvt_ids.dll','vcruntime140.dll','vcruntime140_1.dll')|Where-Object {![IO.File]::Exists((Join-Path $sys $_))}
 if(!$missing){return}
 $vc=Join-Path $env:REVIVAL_TEMP 'vc_redist.x64.exe'
 [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
 try{Invoke-WebRequest 'https://aka.ms/vc14/vc_redist.x64.exe' -UseBasicParsing -OutFile $vc -TimeoutSec 180}catch{throw 'Microsoft Visual C++ x64 is missing. Connect to the internet and run setup again.'}
 $sig=Get-AuthenticodeSignature -LiteralPath $vc
 if($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation,'){throw 'Could not verify Microsoft signature on Visual C++ setup.'}
 $proc=Start-Process -FilePath $vc -ArgumentList '/install /passive /norestart' -Wait -PassThru
 if($proc.ExitCode -eq 3010){throw 'Visual C++ installed. Restart Windows and run this installer again.'}
 if($proc.ExitCode -ne 0){throw "Visual C++ setup returned $($proc.ExitCode)."}
}
function UpdateIni($ini,$out){
 $enc=[Text.UTF8Encoding]::new($false,$true)
 $text=''
 if([IO.File]::Exists($ini)){
  $b=[IO.File]::ReadAllBytes($ini)
  if($b.Length -ge 2){
   if($b[0] -eq 255 -and $b[1] -eq 254){$enc=[Text.Encoding]::Unicode}
   if($b[0] -eq 254 -and $b[1] -eq 255){$enc=[Text.Encoding]::BigEndianUnicode}
  }
  $text=$enc.GetString($b)
 }
 $bom=''
 if($text.StartsWith([string][char]0xfeff,[StringComparison]::Ordinal)){$bom=[string][char]0xfeff;$text=$text.Substring(1)}
 $nl=if($text.Contains("`n") -and !$text.Contains("`r`n")){"`n"}else{"`r`n"}
 $text=$text -replace '(?im)^[ \t]*GameDefaultMap[ \t]*=[ \t]*/Game/Maps/IronTurtle/MP_Canal_V2_P[ \t]*\r?\n?', ''
 $text=$text -replace '(?im)^[ \t]*LocalMapOptions[ \t]*=[ \t]*\?game=/Game/Gameplay/Core/GameModes/TeamCaptureBall_(?:SmallMap_)?GameModeBP\.TeamCaptureBall_(?:SmallMap_)?GameModeBP_C\?DisableBots=[01][ \t]*\r?\n?', ''
 $text=$text -replace '(?im)^[ \t]*ig\.(?:Bots\.Backfill|UseMatchmakingTeams)[ \t]*=[^\r\n]*\r?\n?',''
 $settings="ig.Bots.Backfill=1${nl}ig.UseMatchmakingTeams=0$nl"
 $section=[regex]::Match($text,'(?im)^[ \t]*\[SystemSettings\][ \t]*(?:\r?\n|$)')
 if($section.Success){
  if(!$section.Value.EndsWith("`n")){$settings=$nl+$settings}
  $text=$text.Insert($section.Index+$section.Length,$settings)
 }else{
  if($text -and !$text.EndsWith("`n")){$text+=$nl}
  $text+="[SystemSettings]$nl$settings"
 }
 [IO.File]::WriteAllBytes($out,$enc.GetBytes($bom+$text))
}
function FindRightAxis($base){
 $root=[IO.Path]::GetFullPath((Join-Path $base '../..'))
 $paths=@((Join-Path $root 'Config/SteamVRBindings'),(Join-Path $root 'Content/SteamVRBindings'),(Join-Path $base 'SteamVRBindings'),(Join-Path $root 'Saved/Config/SteamVRBindings'))
 $other=$null
 foreach($dir in $paths){
  if(![IO.Directory]::Exists($dir)){continue}
  foreach($file in Get-ChildItem -LiteralPath $dir -Filter '*.json' -File){
   try{
    $json=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($file.FullName))
    foreach($source in $json.bindings.'/actions/main'.sources){
     if($source.path -notmatch '^/user/hand/right/input/(thumbstick|joystick)$'){continue}
     $axis=[string]$source.inputs.position.output
     if($axis -notmatch '^/actions/main/in/[a-z0-9_.-]{1,96}$'){continue}
     if($json.controller_type -match 'knuckles|valveindex' -or $file.Name -match 'knuckles|valveindex'){return $axis}
     if(!$other){$other=$axis}
    }
   }catch{continue}
  }
 }
 return $other
}
function InstallRevival($base,$local,$src,$hold=$true,$slide=$true,$jump=$true,$shake=$true,$bullets=$true,$blood=$true,$footprints=$true,$blasts=$true,$fog=$true,$harderBots=$true){
 if(![IO.File]::Exists((Join-Path $base 'Firestorm-Win64-Shipping.exe'))){throw 'Invalid Larcenauts game directory.'}
 if(Get-Process -Name 'Firestorm-Win64-Shipping','Larcenauts' -ErrorAction SilentlyContinue){throw 'Close Larcenauts before running setup.'}
 $ini=Join-Path $local 'Firestorm/Saved/Config/WindowsClient/Engine.ini'
 $dll=Join-Path $base 'dwmapi.dll'
 $loader=Join-Path $base 'ue4ss'
 $mod='ue4ss/Mods/CanalProbe/scripts/main.lua'
 $fresh=!(Test-Path -LiteralPath $loader)
 if(Test-Path -LiteralPath (Join-Path $base 'UE4SS.dll')){throw 'Legacy UE4SS found. Restore a clean game before using this installer.'}
 if($fresh -and (Test-Path -LiteralPath $dll)){throw 'An existing dwmapi.dll was found. Setup will not overwrite it.'}
 $work=Split-Path -Parent $src
 $files=[ordered]@{}
 if(!$fresh){
  foreach($file in @('dwmapi.dll','ue4ss/UE4SS.dll','ue4ss/Mods/mods.txt')){
   if(![IO.File]::Exists((Join-Path $base $file))){throw "Incomplete UE4SS installation. Missing $file."}
  }
  $mods=Join-Path $base 'ue4ss/Mods/mods.txt'
  $list=[IO.File]::ReadAllText($mods)
  $pattern='(?im)^[ \t]*CanalProbe[ \t]*:[^\r\n]*\r?\n?'
  $list="CanalProbe : 1`r`n"+($list -replace $pattern,'')
  $files[(Join-Path $base $mod)]=Join-Path $src $mod
  $rock="ue4ss/Mods/CanalProbe/scripts/Rock.png"
  $files[(Join-Path $base $rock)]=Join-Path $src $rock
  $fogTexture="ue4ss/Mods/CanalProbe/scripts/Haze.png"
  $files[(Join-Path $base $fogTexture)]=Join-Path $src $fogTexture
  $crater='ue4ss/Mods/CanalProbe/scripts/Crater.png'
  $files[(Join-Path $base $crater)]=Join-Path $src $crater
  $stick='ue4ss/Mods/CanalProbe/scripts/RevivalStick.dll'
  $files[(Join-Path $base $stick)]=Join-Path $src $stick
  $files[$mods]=Join-Path $work 'mods.new'
  [IO.File]::WriteAllText($files[$mods],$list)
 }else{
  foreach($f in Get-ChildItem -LiteralPath (Join-Path $src 'ue4ss') -File -Recurse){
   $files[(Join-Path $base $f.FullName.Substring($src.Length+1))]=$f.FullName
  }
 }
 if(!$hold){
  $bridge=Join-Path $base 'ue4ss/Mods/CanalProbe/scripts/RevivalStick.dll'
  if(!$jump){$files.Remove($bridge)
  if([IO.File]::Exists($bridge)){$files[$bridge]=$null}}
  $script=[IO.File]::ReadAllText((Join-Path $src $mod))
  $start=$script.IndexOf('local holdSprint=(function()')
  $end=$script.IndexOf('local sprintWorld',$start)
  if($start -lt 0 -or $end -le $start){throw 'Cannot configure sprint option.'}
  $stub="local holdSprint={sample=function()end,reset=function()end,active=function()return false end}`n"
  $files[(Join-Path $base $mod)]=Join-Path $work 'standard.lua'
  [IO.File]::WriteAllText((Join-Path $work 'standard.lua'),$script.Substring(0,$start)+$stub+$script.Substring($end))
 }
 if(!$slide){
  $dest=Join-Path $base $mod
  $script=[IO.File]::ReadAllText($files[$dest])
  $start=$script.IndexOf('local crouchSlide=(function()')
  $end=$script.IndexOf('local sprintArms=',$start)
  if($start -lt 0 -or $end -le $start){throw 'Cannot configure slide option.'}
  $files[$dest]=Join-Path $work 'noslide.lua'
  [IO.File]::WriteAllText($files[$dest],$script.Substring(0,$start)+"local crouchSlide={active=function()return false end,sample=function()end,reset=function()end}`n"+$script.Substring($end))
 }
 $jumpIni=Join-Path $base 'RevivalJump.ini'
 if($jump){
  $axis=FindRightAxis $base
  $files[$jumpIni]=Join-Path $work 'jump.new'
  [IO.File]::WriteAllText($files[$jumpIni],"[Jump]`r`nAxis=$axis`r`n",[Text.Encoding]::ASCII)
 }elseif([IO.File]::Exists($jumpIni)){$files[$jumpIni]=$null}
 if(!$jump){
  $dest=Join-Path $base $mod
  $script=[IO.File]::ReadAllText($files[$dest])
  $start=$script.IndexOf('local stickJump=(function()')
  $end=$script.IndexOf('local crouchSlide=',$start)
  if($start -lt 0 -or $end -le $start){throw 'Cannot configure jump option.'}
  $guard=$script.IndexOf('    local function movement(p)',$start)
  if($guard -lt $start -or $guard -ge $end){throw 'Missing airborne sprint guard.'}
  $files[$dest]=Join-Path $work 'nojump.lua'
  [IO.File]::WriteAllText($files[$dest],$script.Substring(0,$guard)+"    return {blockSprint=blockSprint,sample=function()end,reset=function()end}`nend)()`n"+$script.Substring($end))
 }
 $dest=Join-Path $base $mod
 $script=[IO.File]::ReadAllText($files[$dest])
 $options=[ordered]@{
  'local api={harderBots=true}'="local api={harderBots=$($harderBots.ToString().ToLowerInvariant())}"
  'local fx={enabled=false}'="local fx={enabled=$($shake.ToString().ToLowerInvariant())}"
  'fx.bullets=true'="fx.bullets=$($bullets.ToString().ToLowerInvariant())"
  'fx.blood=true'="fx.blood=$($blood.ToString().ToLowerInvariant())"
  'fx.footprints=true'="fx.footprints=$($footprints.ToString().ToLowerInvariant())"
  'fx.blasts=true'="fx.blasts=$($blasts.ToString().ToLowerInvariant())"
  'local api={fog=true}'="local api={fog=$($fog.ToString().ToLowerInvariant())}"
 }
 foreach($token in $options.Keys){
  if(!$script.Contains($token)){throw "Missing effects setting $token"}
  $script=$script.Replace($token,$options[$token])
 }
 $files[$dest]=Join-Path $work 'effects.lua'
 [IO.File]::WriteAllText($files[$dest],$script)
 # Use the normal backup and rollback transaction. Never glob map saves.
 foreach($leaf in @('ForgeInput.dll','ForgePanel.png','ForgeFocus.png','ForgeField.png','ForgeButton.png','Revival-Forge-Station.txt')){
  $old=if($leaf -eq 'Revival-Forge-Station.txt'){Join-Path $base $leaf}else{Join-Path $base "ue4ss/Mods/CanalProbe/scripts/$leaf"}
  if([IO.File]::Exists($old)){$files[$old]=$null}
 }
 $files[(Join-Path $base 'Collect-Revival.cmd')]=Join-Path $src 'Collect-Revival.cmd'
 $files[$ini]=Join-Path $work 'engine.new'
 UpdateIni $ini $files[$ini]
 if($fresh){$files[$dll]=Join-Path $src 'dwmapi.dll'}
 Runtime
 $backup=Join-Path $base ('RevivalBackup-'+(Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
 [void][IO.Directory]::CreateDirectory($backup)
 $saved=@{}
 $done=New-Object System.Collections.ArrayList
 $dirs=New-Object System.Collections.ArrayList
 foreach($dest in $files.Keys){
  if([IO.File]::Exists($dest)){
   $saved[$dest]=Join-Path $backup ([IO.Path]::GetFileName($dest))
   [IO.File]::Copy($dest,$saved[$dest])
  }
 }
 try{
  foreach($dest in $files.Keys){
   $dir=Split-Path -Parent $dest
   while(![IO.Directory]::Exists($dir)){[void]$dirs.Insert(0,$dir);$dir=Split-Path -Parent $dir}
   [void][IO.Directory]::CreateDirectory((Split-Path -Parent $dest))
   [void]$done.Insert(0,$dest)
   if($null -eq $files[$dest]){[IO.File]::Delete($dest);continue}
   [IO.File]::Copy($files[$dest],$dest,$saved.ContainsKey($dest))
   if((Get-FileHash -LiteralPath $dest).Hash -ne (Get-FileHash -LiteralPath $files[$dest]).Hash){throw "Verification failed for $dest"}
  }
  if(![IO.File]::ReadAllText((Join-Path $base $mod)).Contains('Loaded v1.54.')){throw 'Installed script version mismatch. Expected v1.54.'}
 }catch{
  $reason=$_.Exception.Message
  $failed=$false
  foreach($dest in $done){
   try{
    if($saved.ContainsKey($dest)){[IO.File]::Copy($saved[$dest],$dest,$true)}
    elseif([IO.File]::Exists($dest)){[IO.File]::Delete($dest)}
   }catch{$failed=$true}
  }
  foreach($dir in ($dirs | Sort-Object Length -Descending)){try{[IO.Directory]::Delete($dir,$false)}catch{}}
  if(!$saved.Count){try{[IO.Directory]::Delete($backup)}catch{}}
  if($failed){throw "$reason Rollback incomplete. Check $backup"}
  throw "$reason Installation rolled back."
 }
 if(!$saved.Count){try{[IO.Directory]::Delete($backup)}catch{}}
}
