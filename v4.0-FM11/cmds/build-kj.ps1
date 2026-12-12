param(
    [string]$DosBox = 'C:\emu\DOSBox-X\dosbox-x.exe',
    [int]$TimeoutSec = 1500
)
# Build the MSDOS.SYS with DBCS = TRUE and the Japanese lead byte table (81h-9Fh, E0h-FCh) for the Shift-JIS support: bin\msdos-kanji\MSDOS.SYS and bin\msdos-kanji\COMMAND.COM.
#   INC\DBCS.SW   DBCS = TRUE (console input/echo, backspace, file name parsing treat lead + trail byte as one character)
#   DOS\DOSMES.ASM  DBCS_TAB (the table INT 21h AH=63h returns)
# (the objects of INC - msdata, msdosme, const2, nibdos - are built there and are removed too)
# The sources are patched in a COPY (build\v4kj), not in place.
$fm = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$mst = Split-Path $fm -Parent
$v4 = Join-Path $mst 'v4.0'
$work = Join-Path $fm 'build\v4kj'
Remove-Item $work -Recurse -Force -EA 0
New-Item -ItemType Directory -Force "$work" | Out-Null
robocopy $v4 (Join-Path $work 'v4.0') /E /XD bin build diskimage /NFL /NDL /NJH /NJS /NP | Out-Null
$src = Join-Path $work 'v4.0\src'
function Patch($file, $old, $new) {
    $f = Join-Path $src $file
    $t = [IO.File]::ReadAllText($f)
    if (-not $t.Contains($old)) { throw "$file : text not found: $old" }
    [IO.File]::WriteAllText($f, $t.Replace($old, $new))
}
$nl = "`r`n"
Patch 'INC\DBCS.SW' 'DBCS = FALSE' 'DBCS = TRUE'
Patch 'DOS\DOSMES.ASM' ("`t`tdw`t0`t`t;AN000;  2/12/KK      max number" + $nl + "`t`tdb`t16 dup(0)`t;AN000;  2/12/KK") ("`t`tdw`t6`t`t;FM11: Shift-JIS lead bytes" + $nl + "`t`tdb`t081h,09fh,0e0h,0fch,0,0,10 dup(0)")
# The country information: the date order year-month-day (2 = Japan: the prompt "Enter new date (yy-mm-dd)", 2026-10-24 is accepted), the 24 hour clock
Patch 'DOS\DOSMES.ASM' ("`t dw   0 `t`t      ; date format") ("`t dw   2 `t`t      ; date format (2 = year-month-day)")
Patch 'DOS\DOSMES.ASM' ("`t db   0 `t`t      ; time format") ("`t db   1 `t`t      ; time format (24 hours)")
# Upper case tables (UCASE_TAB, FILE_UCASE_TAB): identity for 80h-FFh.  The DOS upper-cases a file name byte BEFORE it asks TESTKANJ whether it is a lead byte
# (FCB.ASM MUSTGETWORD), so with the CP437 table the lead and trail bytes of a Shift-JIS name were changed (93h -> 'O').  The Japanese DOS has identity tables.
$f = Join-Path $src 'DOS\DOSMES.ASM'
$t = [IO.File]::ReadAllText($f)
$rows = (0..15 | ForEach-Object { $r = $_; "`t`t    db`t" + ((0..7 | ForEach-Object { 128 + 8 * $r + $_ }) -join ',') }) -join $nl
$pat = '(?s)(dw\t128\r\n)(\t\t    db\t[^\r]*\r\n){16}'
$cnt = ([regex]::Matches($t, $pat)).Count
if ($cnt -ne 2) { throw "DOSMES.ASM: $cnt upper case tables found" }
$t = [regex]::Replace($t, $pat, { param($m) $m.Groups[1].Value + $rows + $nl })
[IO.File]::WriteAllText($f, $t)
Get-ChildItem (Join-Path $src 'DOS'), (Join-Path $src 'INC'), (Join-Path $src 'CMD\COMMAND') -File | Where-Object { $_.Extension -in '.obj', '.exe', '.sys', '.map', '.lst', '.crf', '.com' } | Remove-Item -Force
& (Join-Path $fm 'cmds\build.ps1') -V4 (Join-Path $work 'v4.0') -Dir 'DOS', 'CMD\COMMAND' -Log 'kj.log' -DosBox $DosBox -TimeoutSec $TimeoutSec | Select-Object -First 10
$sys = Join-Path $src 'DOS\MSDOS.SYS'
if (-not (Test-Path $sys)) { throw 'MSDOS.SYS was not built' }
New-Item -ItemType Directory -Force (Join-Path $fm 'bin\msdos-kanji') | Out-Null
Copy-Item $sys (Join-Path $fm 'bin\msdos-kanji\MSDOS.SYS') -Force
$cmd = Join-Path $src 'CMD\COMMAND\COMMAND.COM'
if (-not (Test-Path $cmd)) { throw 'COMMAND.COM was not built' }
Copy-Item $cmd (Join-Path $fm 'bin\msdos-kanji\COMMAND.COM') -Force
Get-Item (Join-Path $fm 'bin\msdos-kanji\MSDOS.SYS'), (Join-Path $fm 'bin\msdos-kanji\COMMAND.COM') | Select-Object FullName, Length, LastWriteTime
