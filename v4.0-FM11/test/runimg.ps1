param(
    [Parameter(Mandatory)][string]$Img,                 # a disk image (.2hd), e.g. build\work\NAME.2hd or out-i\fm11dos.2hd
    [string]$Name = 'shot',                             # screenshot: build\work\<Name>.png
    [string[]]$Cmds = @('2026-10-23\r', '\r'),          # typed into the main window (WM_CHAR), '\r' = Enter; the date/time questions first
    [int]$Wait = 45,                                    # seconds until the DOS is up
    [int]$Step = 8,                                     # seconds after every command
    [int[]]$Vk = @(),                                   # then these virtual keys (WM_KEYDOWN/UP: F1 = 0x70, Del = 0x2E ...)
    [string]$Fm11Ps1 = (Join-Path $PSScriptRoot '..\cmds\fm11.ps1')
)
# Boot a disk image in Fm11.exe (8086 mode), type the commands, take a screenshot of the sub screen.  Nothing goes through the OS input queue.
$tmp = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')).Path 'build\work'      # build\work
& (Join-Path $PSScriptRoot '..\cmds\run.ps1') -Img $Img -Name "$Name-boot" -Wait $Wait -Keep 2>&1 | Out-Null
foreach ($t in $Cmds) { & $Fm11Ps1 type $t 2>&1 | Out-Null; Start-Sleep $Step }
if ($Vk.Count) { & (Join-Path $PSScriptRoot 'fm11key.ps1') -Vk $Vk; Start-Sleep $Step }
& $Fm11Ps1 shot (Join-Path $tmp "$Name.png") 2>&1 | Select-Object -Last 1
Get-Process Fm11 -EA 0 | Where-Object { $_.Path -like '*\dos-fm11\*' } | Stop-Process -Force
