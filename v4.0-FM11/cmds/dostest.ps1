param([string]$Name = 'dostest', [string[]]$Lines = @('dir'), [int]$Wait = 30, [int]$Step = 8,
      [string]$Img = (Join-Path $PSScriptRoot '..\bin\unified\fm11dos.d77'), [string]$ImgB = '', [string]$ImgD = '')
# boot the image, answer the date and time prompts, run the command lines, take a screenshot (build\work\<Name>.png)
$here = $PSScriptRoot
$f = Join-Path $here 'fm11.ps1'
& (Join-Path $here 'run.ps1') -Img $Img -Name "$Name-boot" -Wait $Wait -ImgB $ImgB -ImgD $ImgD -Keep | Out-Null
& $f type '10-22-2026\r' | Out-Null; Start-Sleep $Step
& $f type '12:00\r' | Out-Null; Start-Sleep $Step
foreach ($l in $Lines) { & $f type ($l + '\r') | Out-Null; Start-Sleep $Step }
$tmp = Join-Path (Resolve-Path (Join-Path $here '..')).Path 'build\work'
& $f shot (Join-Path $tmp "$Name.png")
Get-Process Fm11 -EA 0 | Where-Object { $_.Path -like '*\dos-fm11\*' } | Stop-Process -Force
