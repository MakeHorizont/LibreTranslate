#Requires -Version 5.1
<#
.SYNOPSIS
    Windows System Tray launcher and supervisor for local LibreTranslate server.
#>
param(
    [string]$HostAddr = "127.0.0.1",
    [int]$BasePort = 5000,
    [string]$LoadOnly = "en,ru",
    [int]$Threads = 4
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Ensure STA for WinForms / Clipboard / NotifyIcon
if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne [System.Threading.ApartmentState]::STA) {
    [System.Windows.Forms.MessageBox]::Show(
        "Запустите скрипт с флагом -STA (используйте start_tray.vbs или start.bat).",
        "LibreTranslate Tray",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    ) | Out-Null
    exit 1
}

# Single-instance lock via Global Named Mutex
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, "Global\LibreTranslate_Tray_Instance_Lock", [ref]$createdNew)
if (-not $createdNew) {
    [System.Windows.Forms.MessageBox]::Show(
        "LibreTranslate Tray уже запущен (проверьте область уведомлений).",
        "LibreTranslate Tray",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Information
    ) | Out-Null
    exit 0
}

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PythonExe = Join-Path $RepoRoot ".venv\Scripts\python.exe"
$LogDir = Join-Path $RepoRoot "logs"
$LogFile = Join-Path $LogDir "libretranslate.log"
$ErrLogFile = Join-Path $LogDir "libretranslate.err.log"
$ConfigFile = Join-Path $PSScriptRoot "config.json"

if (-not (Test-Path $PythonExe)) {
    [System.Windows.Forms.MessageBox]::Show(
        "Не найден виртуальный Python: $PythonExe`nСначала установите зависимости в .venv.",
        "LibreTranslate Tray",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    ) | Out-Null
    $mutex.ReleaseMutex()
    $mutex.Dispose()
    exit 1
}

if (-not (Test-Path $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
}

# Load optional config.json overrides
if (Test-Path $ConfigFile) {
    try {
        $cfg = Get-Content -Path $ConfigFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($cfg.host) { $HostAddr = [string]$cfg.host }
        if ($cfg.port) { $BasePort = [int]$cfg.port }
        if ($cfg.loadOnly) { $LoadOnly = [string]$cfg.loadOnly }
        if ($cfg.threads) { $Threads = [int]$cfg.threads }
    } catch {
        # Fallback to defaults if config.json is malformed
    }
}

Add-Type @"
using System;
using System.Runtime.InteropServices;

public static class NativeWin32 {
    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    public extern static bool DestroyIcon(IntPtr handle);

    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, int uFlags, IntPtr dwItem1, IntPtr dwItem2);
}
"@

function New-TrayIcon {
    param([System.Drawing.Color]$BgColor)
    $bmp = New-Object System.Drawing.Bitmap 32, 32
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)

    $brush = New-Object System.Drawing.SolidBrush($BgColor)
    $g.FillEllipse($brush, 1, 1, 30, 30)

    $font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
    $textBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = [System.Drawing.StringAlignment]::Center
    $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
    $rect = New-Object System.Drawing.RectangleF(0, 0, 32, 32)
    $g.DrawString("LT", $font, $textBrush, $rect, $sf)

    $hIcon = $bmp.GetHicon()
    $icon = [System.Drawing.Icon]::FromHandle($hIcon).Clone()
    [NativeWin32]::DestroyIcon($hIcon) | Out-Null

    $sf.Dispose()
    $textBrush.Dispose()
    $font.Dispose()
    $brush.Dispose()
    $g.Dispose()
    $bmp.Dispose()
    return $icon
}

function Find-FreePort {
    param([string]$Addr, [int]$StartPort)
    $ip = [System.Net.IPAddress]::Parse($Addr)
    for ($p = $StartPort; $p -lt ($StartPort + 25); $p++) {
        $listener = $null
        try {
            $listener = New-Object System.Net.Sockets.TcpListener($ip, $p)
            $listener.Start()
            $listener.Stop()
            return $p
        } catch {
            if ($listener) { try { $listener.Stop() } catch {} }
        }
    }
    return $StartPort
}

$script:ServerProcess = $null
$script:CurrentPort = $BasePort
$script:IsReady = $false

$IconsDir = Join-Path $PSScriptRoot "icons"
$StatusIco = Join-Path $PSScriptRoot "status.ico"
$HubStateDir = Join-Path $env:LOCALAPPDATA "LibreTranslateHub"
$EndpointFile = Join-Path $HubStateDir "endpoint.json"
$LauncherVbs = Join-Path $RepoRoot "start_tray.vbs"

function Write-EndpointState {
    param([bool]$Running)
    try {
        if (-not (Test-Path $HubStateDir)) {
            New-Item -ItemType Directory -Path $HubStateDir -Force | Out-Null
        }
        $payload = [ordered]@{
            url       = "http://$($HostAddr):$($script:CurrentPort)"
            host      = $HostAddr
            port      = $script:CurrentPort
            running   = $Running
            pid       = if ($script:ServerProcess -and -not $script:ServerProcess.HasExited) { $script:ServerProcess.Id } else { $null }
            languages = ($LoadOnly -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
            launcher  = $LauncherVbs
            updatedAt = (Get-Date).ToUniversalTime().ToString("o")
        } | ConvertTo-Json -Depth 3
        $tmp = "$EndpointFile.tmp"
        [System.IO.File]::WriteAllText($tmp, $payload, [System.Text.Encoding]::UTF8)
        Move-Item -Path $tmp -Destination $EndpointFile -Force
    } catch {}
}

function Load-TrayIcon {
    param([string]$IconName, [System.Drawing.Color]$FallbackColor)
    $icoPath = Join-Path $IconsDir "$IconName.ico"
    if (Test-Path $icoPath) {
        return New-Object System.Drawing.Icon($icoPath, 64, 64)
    }
    return New-TrayIcon -BgColor $FallbackColor
}

function Update-ShortcutIcon {
    param([string]$State)
    $src = Join-Path $IconsDir "$State.ico"
    if (Test-Path $src) {
        try {
            Copy-Item -Path $src -Destination $StatusIco -Force
            [NativeWin32]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)
        } catch {}
    }
}

$IconStarting = Load-TrayIcon -IconName "starting" -FallbackColor ([System.Drawing.Color]::FromArgb(217, 119, 6))   # Amber
$IconRunning  = Load-TrayIcon -IconName "running"  -FallbackColor ([System.Drawing.Color]::FromArgb(37, 99, 235))   # Blue
$IconError    = Load-TrayIcon -IconName "stopped"  -FallbackColor ([System.Drawing.Color]::FromArgb(220, 38, 38))   # Red

$NotifyIcon = New-Object System.Windows.Forms.NotifyIcon
$NotifyIcon.Icon = $IconStarting
$NotifyIcon.Text = "LibreTranslate: запуск..."
$NotifyIcon.Visible = $true

$ContextMenu = New-Object System.Windows.Forms.ContextMenuStrip

$StatusItem = New-Object System.Windows.Forms.ToolStripMenuItem("Статус: запуск...")
$StatusItem.Enabled = $false

$OpenUiItem = New-Object System.Windows.Forms.ToolStripMenuItem("Открыть Web UI")
$CopyApiItem = New-Object System.Windows.Forms.ToolStripMenuItem("Копировать URL API (/translate)")
$OpenLogItem = New-Object System.Windows.Forms.ToolStripMenuItem("Открыть лог")
$RestartItem = New-Object System.Windows.Forms.ToolStripMenuItem("Перезапустить сервер")
$ExitItem = New-Object System.Windows.Forms.ToolStripMenuItem("Выход")

$ContextMenu.Items.Add($StatusItem) | Out-Null
$ContextMenu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$ContextMenu.Items.Add($OpenUiItem) | Out-Null
$ContextMenu.Items.Add($CopyApiItem) | Out-Null
$ContextMenu.Items.Add($OpenLogItem) | Out-Null
$ContextMenu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$ContextMenu.Items.Add($RestartItem) | Out-Null
$ContextMenu.Items.Add($ExitItem) | Out-Null

$NotifyIcon.ContextMenuStrip = $ContextMenu

function Stop-LibreTranslateServer {
    if ($script:ServerProcess -and -not $script:ServerProcess.HasExited) {
        try {
            Stop-Process -Id $script:ServerProcess.Id -Force -ErrorAction SilentlyContinue
            $script:ServerProcess.WaitForExit(3000) | Out-Null
        } catch {}
    }
    $script:ServerProcess = $null
    $script:IsReady = $false
}

function Start-LibreTranslateServer {
    Stop-LibreTranslateServer
    $script:CurrentPort = Find-FreePort -Addr $HostAddr -StartPort $BasePort

    $NotifyIcon.Icon = $IconStarting
    $NotifyIcon.Text = "LibreTranslate: запуск на :$($script:CurrentPort)..."
    $StatusItem.Text = "Статус: запуск (:$($script:CurrentPort))..."

    $RunServerPy = Join-Path $PSScriptRoot "run_server.py"
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $PythonExe
    $argsList = "-u `"$RunServerPy`" --host $HostAddr --port $($script:CurrentPort) --threads $Threads"
    if ($LoadOnly -and $LoadOnly.Trim() -ne "") {
        $argsList += " --load-only $($LoadOnly.Trim())"
    }
    $psi.Arguments = $argsList
    $psi.WorkingDirectory = $RepoRoot
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Hidden
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true

    # Force IPv4-friendly behavior / UTF-8
    $psi.EnvironmentVariables["PYTHONIOENCODING"] = "utf-8"

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    $proc.Start() | Out-Null

    # Async log draining so buffers never block the child process
    $outStream = [System.IO.StreamWriter]::new($LogFile, $false, [System.Text.Encoding]::UTF8)
    $errStream = [System.IO.StreamWriter]::new($ErrLogFile, $false, [System.Text.Encoding]::UTF8)
    $outStream.AutoFlush = $true
    $errStream.AutoFlush = $true

    $script:OutHandler = Register-ObjectEvent -InputObject $proc -EventName OutputDataReceived -Action {
        if ($EventArgs.Data) {
            try { $Event.MessageData.WriteLine($EventArgs.Data) } catch {}
        }
    } -MessageData $outStream

    $script:ErrHandler = Register-ObjectEvent -InputObject $proc -EventName ErrorDataReceived -Action {
        if ($EventArgs.Data) {
            try { $Event.MessageData.WriteLine($EventArgs.Data) } catch {}
        }
    } -MessageData $errStream

    $proc.BeginOutputReadLine()
    $proc.BeginErrorReadLine()
    $script:ServerProcess = $proc
}

function Test-ServerHealth {
    if (-not $script:ServerProcess -or $script:ServerProcess.HasExited) {
        $NotifyIcon.Icon = $IconError
        $NotifyIcon.Text = "LibreTranslate: остановлен (см. лог)"
        $StatusItem.Text = "Статус: ошибка запуска"
        if ($script:IsReady) {
            Update-ShortcutIcon -State "stopped"
            Write-EndpointState -Running $false
        }
        $script:IsReady = $false
        return
    }

    try {
        $req = [System.Net.HttpWebRequest]::Create("http://$($HostAddr):$($script:CurrentPort)/health")
        $req.Timeout = 1500
        $resp = $req.GetResponse()
        $statusCode = [int]$resp.StatusCode
        $resp.Close()
        if ($statusCode -eq 200) {
            if (-not $script:IsReady) {
                $script:IsReady = $true
                $NotifyIcon.Icon = $IconRunning
                Update-ShortcutIcon -State "running"
                Write-EndpointState -Running $true
                $NotifyIcon.ShowBalloonTip(
                    2500,
                    "LibreTranslate запущен",
                    "Локальный API готов: http://$($HostAddr):$($script:CurrentPort)",
                    [System.Windows.Forms.ToolTipIcon]::Info
                )
            }
            $NotifyIcon.Text = "LibreTranslate: http://$($HostAddr):$($script:CurrentPort)"
            $StatusItem.Text = "Статус: работает (:$($script:CurrentPort))"
        }
    } catch {
        if (-not $script:IsReady) {
            $NotifyIcon.Icon = $IconStarting
            $NotifyIcon.Text = "LibreTranslate: загрузка моделей (:$($script:CurrentPort))..."
            $StatusItem.Text = "Статус: загрузка моделей..."
        }
    }
}

# Menu and mouse handlers
$OpenUiItem.Add_Click({
    Start-Process "http://$($HostAddr):$($script:CurrentPort)"
})

$CopyApiItem.Add_Click({
    $url = "http://$($HostAddr):$($script:CurrentPort)/translate"
    [System.Windows.Forms.Clipboard]::SetText($url)
    $NotifyIcon.ShowBalloonTip(1500, "LibreTranslate", "Скопировано: $url", [System.Windows.Forms.ToolTipIcon]::Info)
})

$OpenLogItem.Add_Click({
    if (Test-Path $ErrLogFile) {
        Start-Process "notepad.exe" -ArgumentList "`"$ErrLogFile`""
    } elseif (Test-Path $LogFile) {
        Start-Process "notepad.exe" -ArgumentList "`"$LogFile`""
    }
})

$RestartItem.Add_Click({
    Start-LibreTranslateServer
})

$ExitAction = {
    $HealthTimer.Stop()
    Stop-LibreTranslateServer
    Update-ShortcutIcon -State "stopped"
    Write-EndpointState -Running $false
    $NotifyIcon.Visible = $false
    $NotifyIcon.Dispose()
    $IconStarting.Dispose()
    $IconRunning.Dispose()
    $IconError.Dispose()
    [System.Windows.Forms.Application]::Exit()
}

$ExitItem.Add_Click($ExitAction)

$NotifyIcon.Add_DoubleClick({
    Start-Process "http://$($HostAddr):$($script:CurrentPort)"
})

$NotifyIcon.Add_MouseUp({
    param($sender, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        $mi = [System.Windows.Forms.NotifyIcon].GetMethod(
            "ShowContextMenu",
            [System.Reflection.BindingFlags]"Instance,NonPublic"
        )
        if ($mi) { $mi.Invoke($NotifyIcon, $null) }
    }
})

$HealthTimer = New-Object System.Windows.Forms.Timer
$HealthTimer.Interval = 3000
$HealthTimer.Add_Tick({
    Test-ServerHealth
    if ($script:IsReady -and $HealthTimer.Interval -ne 10000) {
        $HealthTimer.Interval = 10000
    } elseif (-not $script:IsReady -and $HealthTimer.Interval -ne 3000) {
        $HealthTimer.Interval = 3000
    }
})

Start-LibreTranslateServer
$HealthTimer.Start()

try {
    [System.Windows.Forms.Application]::Run()
} finally {
    Stop-LibreTranslateServer
    Update-ShortcutIcon -State "stopped"
    Write-EndpointState -Running $false
    try { $mutex.ReleaseMutex() } catch {}
    $mutex.Dispose()
}
