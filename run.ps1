try{
 $ErrorActionPreference='Stop'
 . ([scriptblock]::Create([IO.File]::ReadAllText((Join-Path $env:REVIVAL_TEMP 'setup.ps1'))))
 $base=PickGame
 $hold=$env:REVIVAL_SPRINT -ne "0"
 $slide=$env:REVIVAL_SLIDE -ne "0"
 $jump=$env:REVIVAL_JUMP -ne "0"
 InstallRevival $base $env:LOCALAPPDATA (Join-Path $env:REVIVAL_TEMP 'payload') $hold $slide $jump
 if($jump){Write-Output "Right stick jump enabled"}else{Write-Output "Jump disabled"}
 if($slide){Write-Output 'Sprint slide enabled'}else{Write-Output 'Sprint slide disabled'}
 if($hold){Write-Output 'Hold to Sprint enabled'}else{Write-Output 'Original sprint controls'}
 Write-Output $base
 exit 0
}catch{
 Write-Output $_.Exception.Message
 exit 1
}
