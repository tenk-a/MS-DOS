param(
    [string]$Img = (Join-Path $PSScriptRoot '..\bin\unified\fm11dos.d77'),
    [string]$Name = 'run',                  # screenshots: build\work\<Name>.png (sub screen), <Name>-term.png (USART 0 window)
    [string]$ImgD = '',                     # a 2D image (raw, 327680 bytes) for the 2D drive: DOS drive C (copied to tmp as disk2d.2d)
    [string]$ImgB = '',                     # a second 2HD image for drive B (copied to tmp as diskb.*)
    [int]$Wait = 60,
    [string[]]$Type = @(),                  # lines typed into the USART 0 terminal window (WM_CHAR, no focus change), '\r' = Enter
    [int]$TypeWait = 8,
    [int]$ModeSw = 247,                     # ModeSW bit 1 = 8086 mode (the default of Fm11 is $F5: 6809 mode)
    [string]$Fm11Ps1 = (Join-Path $PSScriptRoot 'fm11.ps1'),
    [switch]$Keep
)
# Boot a disk image of the MS-DOS FM-11 port in Fm11.exe (8086 mode, 2 MHz fixed mode), save screenshots.
# Work area: build\work (git ignored).  Nothing is sent through the OS input queue.
$tmp = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')).Path 'build\work'
New-Item -ItemType Directory -Force $tmp | Out-Null
Get-Process Fm11 -EA 0 | Where-Object { $_.Path -like '*\dos-fm11\*' } | Stop-Process -Force; Start-Sleep 1
$ext = [IO.Path]::GetExtension($Img)
$dst = Join-Path $tmp "disk$ext"
Copy-Item $Img $dst -Force -ErrorAction Stop
$k = 'HKCU:\Software\Culti\Fm11\FM11'
if (-not (Test-Path $k)) { New-Item -Path $k | Out-Null }
Set-ItemProperty $k -Name 'ModeSW' -Value $ModeSw -Type DWord
if ($ImgB) { $dstb = Join-Path $tmp ('diskb' + [IO.Path]::GetExtension($ImgB)); Copy-Item $ImgB $dstb -Force -ErrorAction Stop }
if ($ImgD) {
    $dstd = Join-Path $tmp 'disk2d.2d'
    Copy-Item $ImgD $dstd -Force -ErrorAction Stop
    if ($ImgB) { & $Fm11Ps1 run -H2 $dst -H2b $dstb -D2 $dstd | Out-Null } else { & $Fm11Ps1 run -H2 $dst -D2 $dstd | Out-Null }
} elseif ($ImgB) {
    $dstb = Join-Path $tmp ('diskb' + [IO.Path]::GetExtension($ImgB))
    Copy-Item $ImgB $dstb -Force -ErrorAction Stop
    & $Fm11Ps1 run -H2 $dst -H2b $dstb | Out-Null
} else {
    & $Fm11Ps1 run -H2 $dst | Out-Null
}
Start-Sleep $Wait
foreach ($line in $Type) {
    & $Fm11Ps1 type $line -Win term | Out-Null
    Start-Sleep $TypeWait
}
& $Fm11Ps1 shot (Join-Path $tmp "$Name.png")
try { & $Fm11Ps1 shot (Join-Path $tmp "$Name-term.png") -Win term } catch { Write-Warning 'no USART 0 window' }
if (-not $Keep) { Get-Process Fm11 -EA 0 | Where-Object { $_.Path -like '*\dos-fm11\*' } | Stop-Process -Force }
