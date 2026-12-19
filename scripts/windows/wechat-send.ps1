param([Parameter(Mandatory=$true)][string]$Text)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName Microsoft.VisualBasic
$src = @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public class WxSend {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, UIntPtr dwExtraInfo);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
  [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static string Title(IntPtr h) { var sb = new StringBuilder(256); GetWindowText(h, sb, 256); return sb.ToString(); }
  public static string FgTitle() { return Title(GetForegroundWindow()); }
}
'@
Add-Type $src
$wx = Get-Process -Name Weixin -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle } | Select-Object -First 1
if (-not $wx) { Write-Output '{"ok":false,"error":"wechat not running"}'; exit 1 }
$h = $wx.MainWindowHandle
[WxSend]::ShowWindow($h, 9) | Out-Null
for ($i = 0; $i -lt 3; $i++) {
  [WxSend]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
  [WxSend]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
  [WxSend]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Milliseconds 400
  if ([WxSend]::FgTitle() -eq $wx.MainWindowTitle) { break }
}
if ([WxSend]::FgTitle() -ne $wx.MainWindowTitle) { Write-Output ('{"ok":false,"error":"foreground is not wechat"}'); exit 1 }
$rect = New-Object WxSend+RECT
[void][WxSend]::GetWindowRect($h, [ref]$rect)
$w = $rect.Right - $rect.Left; $hh = $rect.Bottom - $rect.Top
[WxSend]::SetCursorPos([int]($rect.Left + $w * 0.62), [int]($rect.Top + $hh * 0.80)) | Out-Null
Start-Sleep -Milliseconds 180
[WxSend]::mouse_event(0x0002,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [WxSend]::mouse_event(0x0004,0,0,0,[UIntPtr]::Zero)
Start-Sleep -Milliseconds 350
Set-Clipboard -Value $Text
Start-Sleep -Milliseconds 150
[System.Windows.Forms.SendKeys]::SendWait('^v')
Start-Sleep -Milliseconds 500
[System.Windows.Forms.SendKeys]::SendWait('{ENTER}')
Start-Sleep -Milliseconds 600
try {
  [System.IO.File]::WriteAllText(
    (Join-Path $PSScriptRoot 'wechat-self-send.txt'),
    [string][DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds(),
    (New-Object System.Text.UTF8Encoding($false))
  )
} catch {}
Write-Output '{"ok":true}'
