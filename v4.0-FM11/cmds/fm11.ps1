# Fm11.exe test driver for the MS-DOS port to the FM-11: runs a copy of Fm11.exe from %LOCALAPPDATA%\dos-fm11
# and stops / targets only that copy (a Fm11 the user started is never stopped or typed into).
#
#   fm11.ps1 run [-D2 IMG] [-H2 IMG] [-Dip N] [-ModeSw N] [-D2b IMG] [-H2b IMG] [-Com0 HOST:PORT | -Com0 listen:[ADDR:]PORT]
#                                 (re)start Fm11 with images in the 2D0 / 2HD0 (and 1) slots
#                                 -Hd IMG: the hard disk image of HDD0
#                                 -Com0: USART 0 (RS-232C) over TCP, for an Fm11.exe with the options -COM0SOCK / -COM0LISTEN
#   fm11.ps1 shot OUT.png [-Win main|term]   capture a window (term = "USART 0")
#   fm11.ps1 type "TEXT" [-Win main|term]    type TEXT ("\r" = RETURN, "\b" = BS)
#   fm11.ps1 key "F1 S+F2 C+LEFT INS ..."    special keys (WM_KEYDOWN): F1-F12 UP DOWN LEFT RIGHT INS DEL HOME END PGUP PGDN PAUSE, S+ / C+
#   fm11.ps1 stop
#
# Fm11.exe (Nanno's FM-11 simulator, http://nanno.bf1.jp/softlib/man/fm11/,
# the ROMs are built in) has no command line: it reads the disk images and
# the boot DIP switches from the registry (HKCU\Software\Culti\Fm11\FM11:
# 2HD0-3, 2D0-3, DipSW).  The DIP value is $9F by default: bit6 = 0 2HD boot,
# bit5 = 0 2D boot, bit1-0 = ~drive.  It reads them only at the start, so run
# puts the values of the user back as soon as the copy is up.
#
# Fm11.exe (1.2.4 or later) is taken from the folder $env:FM11_HOME, or from
# the folder named in the first line of fm11home.txt beside this script, and
# copied to %LOCALAPPDATA%\dos-fm11 for the run.
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Action,
    [Parameter(Position = 1)][string]$Arg,
    [string]$D2 = '', [string]$H2 = '', [string]$D2b = '', [string]$H2b = '', [string]$Hd = '',
    [int]$Dip = 0x9F,
    [int]$ModeSw = -1,
    [string]$Com0 = '',
    [string]$Win = 'main'
)
$ErrorActionPreference = 'Stop'
$src = $env:FM11_HOME
$homeFile = Join-Path $PSScriptRoot 'fm11home.txt'
if (-not $src -and (Test-Path $homeFile)) { $src = (Get-Content $homeFile -TotalCount 1).Trim() }
if (-not $src -or -not (Test-Path (Join-Path $src 'Fm11.exe'))) { throw 'Fm11.exe not found: set FM11_HOME to its folder' }
$runDir = Join-Path $env:LOCALAPPDATA 'dos-fm11'
$exe = Join-Path $runDir 'Fm11.exe'
$regPath = 'HKCU:\Software\Culti\Fm11\FM11'

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class L {
  [StructLayout(LayoutKind.Sequential)] public struct SI { public int cb; public string r, d, t; public int x, y, xs, ys, xc, yc, fa, fl; public short sw, cb2; public IntPtr r2, i, o, e; }
  [StructLayout(LayoutKind.Sequential)] public struct PI { public IntPtr hp, ht; public int pid, tid; }
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
  static extern bool CreateProcess(string app, string cmd, IntPtr pa, IntPtr ta, bool inh, uint fl, IntPtr env, string dir, ref SI si, out PI pi);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
  public static int Start(string exe, string dir, string args) {
    SI si = new SI(); si.cb = Marshal.SizeOf(typeof(SI)); si.fl = 1; si.sw = 7;   // STARTF_USESHOWWINDOW, SW_SHOWMINNOACTIVE
    PI pi;
    string cmd = args.Length > 0 ? "\"" + exe + "\" " + args : null;
    if (!CreateProcess(exe, cmd,IntPtr.Zero, IntPtr.Zero, false, 0, IntPtr.Zero, dir, ref si, out pi)) throw new Exception("CreateProcess failed " + Marshal.GetLastWin32Error());
    return pi.pid;
  }
  public static void Quiet(IntPtr h) {
    ShowWindow(h, 4);                                                    // SW_SHOWNOACTIVATE
    SetWindowPos(h, (IntPtr)1, 0, 0, 0, 0, 0x13);                         // HWND_BOTTOM, SWP_NOSIZE | SWP_NOMOVE | SWP_NOACTIVATE
  }
}
'@
Add-Type @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class W {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc p, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern short VkKeyScan(char c);
  [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint type);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  public static List<IntPtr> Windows(uint pid) {
    var r = new List<IntPtr>();
    EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) r.Add(h); return true; }, IntPtr.Zero);
    return r;
  }
  public static string Title(IntPtr h) { var s = new StringBuilder(256); GetWindowText(h, s, 256); return s.ToString(); }
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr h, EnumProc p, IntPtr l);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
  // The emulator takes characters from WM_CHAR: post it to the window and its children,
  // so nothing is typed through the OS input queue and the focus stays where it is.
  public static void Char(IntPtr top, char c, int gap) {
    var l = new List<IntPtr>(); l.Add(top);
    EnumChildWindows(top, (h, x) => { l.Add(h); return true; }, IntPtr.Zero);
    foreach (var h in l) PostMessage(h, 0x0102, (IntPtr)c, (IntPtr)1);
    System.Threading.Thread.Sleep(gap);
  }
  public static void Key(IntPtr top, int vk, bool up, int gap) {
    var l = new List<IntPtr>(); l.Add(top);
    EnumChildWindows(top, (h, x) => { l.Add(h); return true; }, IntPtr.Zero);
    foreach (var h in l) PostMessage(h, up ? 0x0101u : 0x0100u, (IntPtr)vk, (IntPtr)1);
    System.Threading.Thread.Sleep(gap);
  }
}
'@
[W]::SetProcessDPIAware() | Out-Null

function Get-Fm11 { Get-Process Fm11 -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe } | Select-Object -First 1 }

function Get-Target($p, $which) {
    # main = the machine window, term = "USART 0", anything else = a window title
    $want = if ($which -eq 'term') { 'USART 0' } elseif ($which -eq 'main') { $null } else { $which }
    foreach ($h in [W]::Windows([uint32]$p.Id)) {
        $t = [W]::Title($h)
        if ($want) { if ($t -eq $want) { return $h } }
        elseif ($t -notlike 'USART*') { return $h }
    }
    throw "window '$which' not found"
}

function Set-Reg {
    # New-Item -Force would wipe the other values (RealSpeed, ...) of an existing key
    if (-not (Test-Path $regPath)) { New-Item -Path $regPath | Out-Null }
    # 2 MHz fixed mode: the emulator otherwise runs the CPU 50-100 times too fast
    Set-ItemProperty -Path $regPath -Name 'RealSpeed' -Value 1 -Type DWord
    foreach ($k in '2HD0', '2HD1', '2HD2', '2HD3', '2D0', '2D1', '2D2', '2D3', 'HDD0', 'HDD1', 'HDD2', 'HDD3', 'Com0Sock', 'Com1Sock', 'Com2Sock', 'Com3Sock', 'Com4Sock') {
        Set-ItemProperty -Path $regPath -Name $k -Value '' -Type String
    }
    if ($H2) { Set-ItemProperty -Path $regPath -Name '2HD0' -Value $H2 -Type String }
    if ($H2b) { Set-ItemProperty -Path $regPath -Name '2HD1' -Value $H2b -Type String }
    if ($D2) { Set-ItemProperty -Path $regPath -Name '2D0' -Value $D2 -Type String }
    if ($D2b) { Set-ItemProperty -Path $regPath -Name '2D1' -Value $D2b -Type String }
    if ($Hd) { Set-ItemProperty -Path $regPath -Name 'HDD0' -Value $Hd -Type String }
    Set-ItemProperty -Path $regPath -Name 'DipSW' -Value $Dip -Type DWord
    if ($ModeSw -ge 0) { Set-ItemProperty -Path $regPath -Name 'ModeSW' -Value $ModeSw -Type DWord }
}

function Get-Reg {
    $r = @{}
    if (Test-Path $regPath) {
        $key = Get-Item $regPath
        foreach ($n in $key.GetValueNames()) { $r[$n] = @($key.GetValueKind($n), $key.GetValue($n)) }
    }
    $r
}

function Restore-Reg($old) {
    foreach ($n in $old.Keys) { Set-ItemProperty -Path $regPath -Name $n -Value $old[$n][1] -Type $old[$n][0] }
    foreach ($n in (Get-Item $regPath).GetValueNames()) { if (-not $old.ContainsKey($n)) { Remove-ItemProperty -Path $regPath -Name $n } }
}

switch ($Action) {
    'run' {
        $p = Get-Fm11
        Get-Process Fm11 -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe } | Stop-Process -Force
        Start-Sleep -Milliseconds 500
        New-Item -ItemType Directory -Force $runDir | Out-Null
        Copy-Item (Join-Path $src 'Fm11.exe') $exe -Force
        # no focus stealing: the process is started minimized WITHOUT activation (SW_SHOWMINNOACTIVE), then its window is restored without
        # activation (SW_SHOWNOACTIVATE) and put at the bottom of the window stack (the user keeps typing where he was)
        $cl = ''
        if ($Com0 -match '^listen:(.+)$') { $cl = "-COM0LISTEN $($Matches[1])" }
        elseif ($Com0 -match '^(.+):(\d+)$') { $cl = "-COM0SOCK $($Matches[1]) $($Matches[2])" }
        elseif ($Com0) { throw "-Com0 HOST:PORT or listen:[ADDR:]PORT" }
        $old = Get-Reg
        try {
            Set-Reg
            $pid2 = [L]::Start($exe, $runDir, $cl)
            $p = Get-Process -Id $pid2
            $p.WaitForInputIdle(10000) | Out-Null
            for ($i = 0; $i -lt 50; $i++) {
                $hs = [W]::Windows([uint32]$p.Id)
                if ($hs.Count) { foreach ($h in $hs) { [L]::Quiet($h) }; break }
                Start-Sleep -Milliseconds 100
            }
            Start-Sleep -Seconds 2
        } finally {
            Restore-Reg $old
        }
        "started Fm11 pid $($p.Id)"
    }
    'shot' {
        $p = Get-Fm11; if (-not $p) { throw 'Fm11 is not running' }
        $h = Get-Target $p $Win
        $r = New-Object W+RECT; [W]::GetClientRect($h, [ref]$r) | Out-Null
        $bmp = New-Object System.Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $dc = $g.GetHdc(); [W]::PrintWindow($h, $dc, 3) | Out-Null; $g.ReleaseHdc($dc)
        $bmp.Save($Arg, [System.Drawing.Imaging.ImageFormat]::Png)
        "saved $Arg ($($bmp.Width)x$($bmp.Height))"
    }
    'type' {
        $p = Get-Fm11; if (-not $p) { throw 'Fm11 is not running' }
        $h = Get-Target $p $Win
        $gap = if ($env:FM11_GAP) { [int]$env:FM11_GAP } else { 150 }
        $n = 0
        foreach ($m in [regex]::Matches($Arg, '\\r|\\b|.')) {
            $c = $m.Value
            if ($c -eq '\r') { $ch = [char]13 } elseif ($c -eq '\b') { $ch = [char]8 } else { $ch = [char]$c }
            [W]::Char($h, $ch, $gap)
            $n++
        }
        "typed $n keys"
    }
    'key' {
        $p = Get-Fm11; if (-not $p) { throw 'Fm11 is not running' }
        $h = Get-Target $p $Win
        $gap = if ($env:FM11_GAP) { [int]$env:FM11_GAP } else { 150 }
        $vk = @{ UP = 0x26; DOWN = 0x28; LEFT = 0x25; RIGHT = 0x27; INS = 0x2D; DEL = 0x2E; HOME = 0x24; END = 0x23; PGUP = 0x21; PGDN = 0x22; PAUSE = 0x13 }
        1..12 | ForEach-Object { $vk["F$_"] = 0x6F + $_ }
        $n = 0
        foreach ($t in ($Arg -split '\s+' | Where-Object { $_ })) {
            $mods = @()
            while ($t -match '^([SC])\+(.+)$') { $mods += if ($Matches[1] -eq 'S') { 0x10 } else { 0x11 }; $t = $Matches[2] }
            if (-not $vk.ContainsKey($t)) { throw "unknown key $t" }
            foreach ($m in $mods) { [W]::Key($h, $m, $false, 30) }
            [W]::Key($h, $vk[$t], $false, 30)
            [W]::Key($h, $vk[$t], $true, 30)
            foreach ($m in $mods) { [W]::Key($h, $m, $true, 30) }
            Start-Sleep -Milliseconds $gap
            $n++
        }
        "sent $n keys"
    }
    'windows' {
        $p = Get-Fm11; if (-not $p) { throw 'Fm11 is not running' }
        foreach ($h in [W]::Windows([uint32]$p.Id)) { '{0} "{1}"' -f $h, [W]::Title($h) }
    }
    'stop' {
        $p = Get-Fm11
        if ($p) { Get-Process Fm11 -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe } | Stop-Process -Force; 'stopped' }
    }
    default { throw "unknown action $Action" }
}
