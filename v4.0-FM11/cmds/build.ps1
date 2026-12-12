param(
    [string[]]$Dir = @(''),                 # directories under v4.0\src to build (nmake in each), '' = everything
    [string]$Log = 'build.log',             # log file, in the tmp folder next to the checkout
    [string]$DosBox = 'C:\emu\DOSBox-X\dosbox-x.exe',
    [string]$Target = '',                   # nmake target, e.g. clean
    [int]$TimeoutSec = 1500,
    [string]$V4 = ''                        # the v4.0 source tree (default: ..\v4.0 next to this folder)
)
# Build MS-DOS 4.0 with the original 16-bit tools of v4.0\src\TOOLS (MASM 5, LINK, NMAKE, ...) in DOSBox-X.
# The checkout lives in <something>\MS-DOS (git-ignored by the parent folder); build\work is the work area.
# Needs the sources with CRLF line ends (git config core.autocrlf true) and without U+FFFD (fix-fffd.ps1).
# The commands in C use the C headers of src\TOOLS\BLD\INC and the C run-time libraries of src\TOOLS\BLD\LIB.
if (-not $V4) { $V4 = Join-Path $PSScriptRoot '..\..\v4.0' }
$v4 = (Resolve-Path $V4).Path                                     # ...\v4.0
$tmp = if ($PSBoundParameters.ContainsKey('V4')) { Join-Path (Split-Path $v4 -Parent) 'tmp' } else { Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')).Path 'build\work' }
New-Item -ItemType Directory -Force $tmp | Out-Null
$builds = ($Dir | ForEach-Object {
    $sub = if ($_) { '\src\' + $_.Trim('\') } else { '\src' }
    "d:`ncd $sub`nnmake -I $Target >> e:\$Log"
}) -join "`n"
$conf = Join-Path $tmp 'build.conf'
@"
[sdl]
fullscreen=false
output=surface
[dosbox]
title=msdos40-build
[cpu]
core=normal
cputype=486
cycles=max
[autoexec]
@echo off
mount d $v4
mount e $tmp
d:
cd \src
call setenv.bat
set INCLUDE=d:\src\tools\bld\inc;d:\src\h
set LIB=d:\src\tools\bld\lib
$builds
exit
"@ | Set-Content -Path $conf -Encoding ascii
Remove-Item (Join-Path $tmp $Log) -EA 0
$p = Start-Process $DosBox -ArgumentList '-conf', $conf, '-fastlaunch', '-nopromptfolder' -PassThru -WindowStyle Minimized
if (-not $p.WaitForExit($TimeoutSec * 1000)) { $p.Kill(); Write-Warning 'timed out' }
Get-Content (Join-Path $tmp $Log) | Select-String -Pattern 'error|fatal|warning L' | Select-Object -First 20
