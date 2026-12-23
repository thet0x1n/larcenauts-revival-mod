try{
 $ErrorActionPreference='Stop'
 . ([scriptblock]::Create([IO.File]::ReadAllText((Join-Path $env:REVIVAL_TEMP 'setup.ps1'))))
 $base=PickGame
 InstallRevival $base $env:LOCALAPPDATA (Join-Path $env:REVIVAL_TEMP 'payload')
 Write-Output $base
 exit 0
}catch{
 Write-Output $_.Exception.Message
 exit 1
}
