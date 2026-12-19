param(
  [string]$DataDir = $PSScriptRoot,
  [string]$TaskName = 'DSH-WatchBot'
)
$ErrorActionPreference = 'Stop'
if (-not $DataDir) { $DataDir = $PSScriptRoot }
$script = Join-Path $DataDir 'watch-task.ps1'
if (-not (Test-Path $script)) { throw "watch-task.ps1 not found in $DataDir" }

$arguments = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $script + '" -Dir "' + $DataDir + '"'
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arguments
$trigger = New-ScheduledTaskTrigger -Once -At ((Get-Date).AddSeconds(15)) `
  -RepetitionInterval (New-TimeSpan -Minutes 1) `
  -RepetitionDuration (New-TimeSpan -Days 3650)
$settings = New-ScheduledTaskSettingsSet `
  -AllowStartIfOnBatteries `
  -DontStopIfGoingOnBatteries `
  -StartWhenAvailable `
  -Hidden `
  -ExecutionTimeLimit (New-TimeSpan -Minutes 2)
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force | Out-Null
Write-Output "Windows task '$TaskName' registered for $DataDir"
