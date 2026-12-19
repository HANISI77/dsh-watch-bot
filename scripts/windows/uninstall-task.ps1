param(
  [string]$TaskName = 'DSH-WatchBot',
  [string]$DataDir = $PSScriptRoot,
  [switch]$RemoveData
)
$ErrorActionPreference = 'SilentlyContinue'
Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
if ($RemoveData -and $DataDir -and (Test-Path $DataDir)) {
  Remove-Item -LiteralPath $DataDir -Recurse -Force
}
Write-Output "Windows task '$TaskName' removed."
