param(
    [switch]$AutoStart
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$VbsPath = Join-Path $RepoRoot "start_tray.vbs"
$IconsDir = Join-Path $PSScriptRoot "icons"
$StatusIco = Join-Path $PSScriptRoot "status.ico"
$BuildIcons = Join-Path $PSScriptRoot "build_icons.ps1"

if (-not (Test-Path $VbsPath)) {
    throw "Не найден файл запуска: $VbsPath"
}

if (-not (Test-Path (Join-Path $IconsDir "running.ico")) -or -not (Test-Path (Join-Path $IconsDir "stopped.ico"))) {
    & $BuildIcons
}

$isRunning = $false
try {
    $req = [System.Net.HttpWebRequest]::Create("http://127.0.0.1:5000/health")
    $req.Timeout = 1000
    $resp = $req.GetResponse()
    if ([int]$resp.StatusCode -eq 200) { $isRunning = $true }
    $resp.Close()
} catch {}

$initialIcon = if ($isRunning) { Join-Path $IconsDir "running.ico" } else { Join-Path $IconsDir "stopped.ico" }
Copy-Item -Path $initialIcon -Destination $StatusIco -Force

$WshShell = New-Object -ComObject WScript.Shell

$DesktopDir = [Environment]::GetFolderPath("Desktop")
$DesktopLnk = Join-Path $DesktopDir "LibreTranslate.lnk"
$Shortcut = $WshShell.CreateShortcut($DesktopLnk)
$Shortcut.TargetPath = "wscript.exe"
$Shortcut.Arguments = "`"$VbsPath`""
$Shortcut.WorkingDirectory = $RepoRoot
$Shortcut.IconLocation = "$StatusIco,0"
$Shortcut.Description = "Локальный сервер перевода LibreTranslate (Tray)"
$Shortcut.Save()
Write-Output "Создан ярлык на Рабочем столе: $DesktopLnk (иконка: $(Split-Path -Leaf $initialIcon))"

if ($AutoStart) {
    $StartupDir = [Environment]::GetFolderPath("Startup")
    $StartupLnk = Join-Path $StartupDir "LibreTranslate.lnk"
    $AutoShortcut = $WshShell.CreateShortcut($StartupLnk)
    $AutoShortcut.TargetPath = "wscript.exe"
    $AutoShortcut.Arguments = "`"$VbsPath`""
    $AutoShortcut.WorkingDirectory = $RepoRoot
    $AutoShortcut.IconLocation = "$StatusIco,0"
    $AutoShortcut.Description = "Автозапуск LibreTranslate (Tray)"
    $AutoShortcut.Save()
    Write-Output "Создан ярлык в автозагрузке: $StartupLnk"
}

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class ShellNotify {
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, int uFlags, IntPtr dwItem1, IntPtr dwItem2);
}
"@
[ShellNotify]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)
