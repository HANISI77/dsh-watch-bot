param([string]$OutDir = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Add-Type -AssemblyName System.Drawing
$sig = @'
using System;
using System.Runtime.InteropServices;
public class WatchBotWin {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdcBlt, uint nFlags);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out RECT rect);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hwnd);
  public struct RECT { public int Left, Top, Right, Bottom; }
}
'@
if (-not ('WatchBotWin' -as [type])) { Add-Type $sig }

try {
  $p = Get-Process -Name Weixin -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle } | Select-Object -First 1
  if (-not $p) { Write-Output '{"ok":false,"error":"wechat not running"}'; exit 0 }
  if ([WatchBotWin]::IsIconic($p.MainWindowHandle)) { Write-Output '{"ok":false,"error":"minimized"}'; exit 0 }

  $rect = New-Object WatchBotWin+RECT
  [void][WatchBotWin]::GetWindowRect($p.MainWindowHandle, [ref]$rect)
  $w = $rect.Right - $rect.Left
  $h = $rect.Bottom - $rect.Top
  if ($w -lt 200 -or $h -lt 200) { Write-Output '{"ok":false,"error":"bad window size"}'; exit 0 }

  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $hdc = $g.GetHdc()
  $ok = [WatchBotWin]::PrintWindow($p.MainWindowHandle, $hdc, 2)
  $g.ReleaseHdc($hdc)
  $g.Dispose()
  if (-not $ok) { Write-Output '{"ok":false,"error":"printwindow failed"}'; exit 0 }

  if (-not $OutDir) { $OutDir = $PSScriptRoot }
  $latest = Join-Path $OutDir 'wechat-latest.png'
  $bmp.Save($latest, [System.Drawing.Imaging.ImageFormat]::Png)

  # chat-list region (relative to window)
  $x0 = [int]($w * 0.075); $y0 = [int]($h * 0.105)
  $cw = [int]($w * 0.31); $ch = [int]($h * 0.45)
  $crop = New-Object System.Drawing.Bitmap $cw, $ch
  $cg = [System.Drawing.Graphics]::FromImage($crop)
  $cg.DrawImage($bmp, (New-Object System.Drawing.Rectangle 0, 0, $cw, $ch), (New-Object System.Drawing.Rectangle $x0, $y0, $cw, $ch), [System.Drawing.GraphicsUnit]::Pixel)
  $cg.Dispose()

  $ms = New-Object System.IO.MemoryStream
  $crop.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
  $sha = [System.Security.Cryptography.SHA256]::Create()
  $hash = -join ($sha.ComputeHash($ms.ToArray()) | ForEach-Object { $_.ToString('x2') })

  $bmp.Dispose(); $crop.Dispose(); $ms.Dispose()
  $o = [ordered]@{ ok = $true; hash = $hash; saved = $latest; w = $w; h = $h }
  $o | ConvertTo-Json -Compress
} catch {
  $o = [ordered]@{ ok = $false; error = $_.Exception.Message }
  $o | ConvertTo-Json -Compress
}
