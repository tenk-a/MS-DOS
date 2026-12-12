param(
    [Parameter(Mandatory)][string]$Img,
    [string]$Name = 'pg',                               # screenshots build\work\<Name>0.png, <Name>1.png ...
    [string]$Cmd = 'test\r',                            # the program to start (after the date and time questions)
    [int]$Pages = 5,                                    # shots; before every further shot a space is typed (the program waits for a key)
    [int]$Wait = 45,
    [int]$Step = 12,
    [string]$Fm11Ps1 = (Join-Path $PSScriptRoot '..\cmds\fm11.ps1')
)
# Boot an image in Fm11, start a program that pages through screens on a key, take a screenshot per page.
$tmp = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')).Path 'build\work'
& (Join-Path $PSScriptRoot '..\cmds\run.ps1') -Img $Img -Name "$Name-boot" -Wait $Wait -Keep 2>&1 | Out-Null
foreach ($t in @('2026-10-23\r', '\r', $Cmd)) { & $Fm11Ps1 type $t 2>&1 | Out-Null; Start-Sleep $Step }
for ($i = 0; $i -lt $Pages; $i++) {
    & $Fm11Ps1 shot (Join-Path $tmp "$Name$i.png") 2>&1 | Select-Object -Last 1
    if ($i -lt $Pages - 1) { & $Fm11Ps1 type ' ' 2>&1 | Out-Null; Start-Sleep $Step }
}
Get-Process Fm11 -EA 0 | Where-Object { $_.Path -like '*\dos-fm11\*' } | Stop-Process -Force
