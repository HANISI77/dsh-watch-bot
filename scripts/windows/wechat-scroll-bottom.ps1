param([string]$Dir = '')
$ErrorActionPreference = 'SilentlyContinue'

$sig = @'
using System;
using System.Runtime.InteropServices;
public class WatchBotScroll {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, int dx, int dy, int dwData, UIntPtr dwExtraInfo);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  public struct RECT { public int Left, Top, Right, Bottom; }
}
'@
if (-not ('WatchBotScroll' -as [type])) { Add-Type $sig }

try {
  $p = Get-Process -Name Weixin -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle } | Select-Object -First 1
  if (-not $p) { exit 0 }
  $h = $p.MainWindowHandle
  $prev = [WatchBotScroll]::GetForegroundWindow()

  [WatchBotScroll]::ShowWindow($h, 9) | Out-Null
  [WatchBotScroll]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
  [WatchBotScroll]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
  [WatchBotScroll]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Milliseconds 300

  $rect = New-Object WatchBotScroll+RECT
  [void][WatchBotScroll]::GetWindowRect($h, [ref]$rect)
  $w = $rect.Right - $rect.Left
  $hh = $rect.Bottom - $rect.Top
  if ($w -lt 200 -or $hh -lt 200) { exit 0 }

  [WatchBotScroll]::SetCursorPos([int]($rect.Left + $w * 0.55), [int]($rect.Top + $hh * 0.35)) | Out-Null
  Start-Sleep -Milliseconds 120
  for ($i = 0; $i -lt 12; $i++) {
    [WatchBotScroll]::mouse_event(0x0800, 0, 0, -120, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 60
  }
  Start-Sleep -Milliseconds 400

  if ($prev -ne [IntPtr]::Zero -and $prev -ne $h) {
    [WatchBotScroll]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
    [WatchBotScroll]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
    [WatchBotScroll]::SetForegroundWindow($prev) | Out-Null
  }
} catch {}
exit 0
