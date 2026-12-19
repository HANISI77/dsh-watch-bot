param([string]$Dir = '')
$ErrorActionPreference = 'Continue'
if (-not $Dir) { $Dir = $PSScriptRoot }

$hashState = Join-Path $Dir 'wechat-state.txt'
$textState = Join-Path $Dir 'wechat-text-state.txt'
$request = Join-Path $Dir 'wake-request.json'
$detect = Join-Path $Dir 'wechat-detect.ps1'
$scroll = Join-Path $Dir 'wechat-scroll-bottom.ps1'
$ocr = Join-Path $Dir 'ocr.ps1'
$latest = Join-Path $Dir 'wechat-latest.png'
$ocrTxt = Join-Path $Dir 'wechat-latest.txt'
$selfFile = Join-Path $Dir 'wechat-self-send.txt'
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Save-Utf8([string]$Path, [string]$Value) {
  [System.IO.File]::WriteAllText($Path, $Value, $utf8)
}

function Read-Text([string]$Path) {
  if (Test-Path $Path) {
    return (Get-Content -Path $Path -Raw -Encoding UTF8)
  }
  return $null
}

try {
  $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $detect -OutDir $Dir 2>$null
  $line = @($out) | Where-Object { $_ -match '^\{' } | Select-Object -Last 1
  if (-not $line) { exit 0 }
  $j = $line | ConvertFrom-Json
  if (-not $j.ok) { exit 0 }

  $prevHash = Read-Text $hashState
  if ($null -eq $prevHash) {
    Save-Utf8 $hashState $j.hash
    exit 0
  }
  if ($prevHash.Trim() -eq $j.hash) { exit 0 }

  # The chat list changed. Scroll the open chat to its newest message and recapture.
  try {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $scroll -Dir $Dir 2>$null | Out-Null
  } catch {}
  $out2 = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $detect -OutDir $Dir 2>$null
  $line2 = @($out2) | Where-Object { $_ -match '^\{' } | Select-Object -Last 1
  if ($line2) {
    $j2 = $line2 | ConvertFrom-Json
    if ($j2.ok) { $j = $j2 }
  }
  Save-Utf8 $hashState $j.hash

  try {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ocr -ImagePath $latest -OutFile $ocrTxt 2>$null
  } catch {}
  $norm = ''
  try { $norm = ((Get-Content -Path $ocrTxt -Raw -Encoding UTF8) -replace '\s+', '') } catch {}
  if (-not $norm) { exit 0 }

  $prevText = Read-Text $textState
  if ($null -eq $prevText) {
    Save-Utf8 $textState $norm
    exit 0
  }
  $changed = ($norm -ne $prevText.Trim())
  Save-Utf8 $textState $norm
  if (-not $changed) { exit 0 }

  $self = [long]0
  $now = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  try {
    $st = Read-Text $selfFile
    if ($st) { [void][long]::TryParse($st.Trim(), [ref]$self) }
  } catch {}
  if (($self -gt 0) -and (($now - $self) -lt 90000)) { exit 0 }

  $req = [ordered]@{
    ts = $now
    kind = 'wechat'
    hash = $j.hash.Substring(0, 12)
  }
  ($req | ConvertTo-Json -Compress) | Set-Content -Path $request -Encoding UTF8
} catch {}
exit 0
