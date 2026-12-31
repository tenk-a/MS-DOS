param(
    [ValidateSet('disks', 'disks2d', 'all', 'base', 'hd')][string]$Set = 'disks',
    [switch]$NoBios,
    [string]$ConsBin = '',
    [switch]$Experimental
)
# The disk images of the MS-DOS 4.0 FM-11 port on Windows (what "make disks" / "make disks2d" of the Makefile do in WSL):
#   mkdisks.ps1            diskimage\md*.d77, md11xtdv.img, md11_hdd.img   (2D: md10base md10bas2 md10dwbt only)
#   mkdisks.ps1 -Set disks2d   the other 2D disks      -Set all   both      -Set base   md11base only
#   mkdisks.ps1 -Set hd        diskimage\md11hdbt.d77 (md11xtdv with FMHDFMT.COM, which makes a hard disk that boots on
#                              the FM-11) only, from the tree an earlier run left
#   -Experimental (or FM711MISC_EXPERIMENTAL=1)   also the experimental disks md11x512 md11x256 (512 / 256 byte sectors)
# Before: cmds\build.ps1 (and build-kj.ps1, build-hi.ps1), 86\VZ-Misc, tools\dskimg (FM11), machine\fm-11\romsave (dos);
# 86\fm11bios is built here (bld\build.ps1: nasm and g++ in PATH) unless -NoBios.  The work is in build\ and bin\.
$ErrorActionPreference = 'Stop'
if ($env:FM711MISC_EXPERIMENTAL -eq '1') { $Experimental = $true }
$fm = Split-Path $PSScriptRoot
Set-Location $fm
$src = '..\v4.0\src'
$fb = '..\..\fm11bios'
$root = '..\..\..'
$common = 'bin\fm11'
$mk = "$fb\cmds\mkfm11dos.exe"

function Run {
    param([string]$Exe, [string[]]$A)
    & $Exe @A
    if ($LASTEXITCODE) { throw "$Exe $A : exit $LASTEXITCODE" }
}
function NewDir { param([string]$D) New-Item -ItemType Directory -Force $D | Out-Null }
function ClearDir {
    param([string]$D)
    if (Test-Path $D) { Remove-Item $D -Recurse -Force -Confirm:$false }
    NewDir $D
}
function Put {
    param([string[]]$Files, [string]$Dir, [string]$As = '')
    foreach ($f in $Files) {
        if (-not (Test-Path $f -PathType Leaf)) { throw "no file $f" }
        $n = $As
        if (-not $n) { $n = (Split-Path $f -Leaf).ToUpper() }
        Copy-Item $f (Join-Path $Dir $n) -Force
    }
}
function CopyTree {
    param([string]$From, [string]$To)
    if (Test-Path $To) { Remove-Item $To -Recurse -Force -Confirm:$false }
    Copy-Item $From $To -Recurse
}
function Drop {
    param([string]$Dir, [string[]]$Names)
    foreach ($n in $Names) {
        $p = Join-Path $Dir $n
        if (Test-Path $p) { Remove-Item $p -Force -Confirm:$false }
    }
}
function Existing { param([string[]]$Files) @($Files | Where-Object { Test-Path $_ -PathType Leaf }) }
function Pick {
    param([string]$A, [string]$B)
    if (Test-Path $A) { $A } else { $B }
}
function Join2 {
    param([string[]]$Files, [string]$Out)
    $b = New-Object IO.MemoryStream
    foreach ($f in $Files) { $x = [IO.File]::ReadAllBytes((Join-Path $PWD $f)); $b.Write($x, 0, $x.Length) }
    [IO.File]::WriteAllBytes((Join-Path $PWD $Out), $b.ToArray())
}
function Sjis {
    param([string]$From, [string]$To)
    $t = [IO.File]::ReadAllText((Join-Path $PWD $From), [Text.Encoding]::UTF8) -replace "`r?`n", "`r`n"
    [IO.File]::WriteAllText((Join-Path $PWD $To), $t, [Text.Encoding]::GetEncoding(932))
}
# License OUT PARTS: one text (Shift-JIS) with the list "NAME: LICENSE" and then every license text; a part = NAME, LICENSE, FILE [, 'sjis']
function License {
    param([string]$Out, [object[]]$Parts)
    $sj = [Text.Encoding]::GetEncoding(932)
    $bar = '-' * 72
    $t = @('The software on this disk and its licenses', '')
    foreach ($p in $Parts) { $t += "  $($p[0]): $($p[1])" }
    foreach ($p in $Parts) {
        $e = [Text.Encoding]::UTF8
        if ($p.Count -gt 3) { $e = $sj }
        $b = [IO.File]::ReadAllText((Join-Path $PWD $p[2]), $e).Trim()
        $t += @('', $bar, "$($p[0]): $($p[1])", $bar) + ($b -split "`r?`n")
    }
    [IO.File]::WriteAllText((Join-Path $PWD $Out), (($t -join "`r`n") + "`r`n"), $sj)
}
function Sorted {
    param([string]$Dir)
    $l = [Collections.Generic.List[string]]::new()
    foreach ($f in (Get-ChildItem $Dir)) { $l.Add("$Dir/$($f.Name)") }
    $l.Sort([StringComparer]::Ordinal)
    $l.ToArray()
}
# HdFmt OUT: FMHDFMT.COM, the program of 86\fm11bios and the first sectors of a hard disk that boots
$hb = @("--stage0", "$fb/bin/unified/fmboothd.bin", "--msboot", "$src/BOOT/MSBOOT.BIN", "--shim", "$fb/bin/unified/fmbios.bin")
function HdFmt { param([string]$Out) Run $mk (@("hdfmt", $Out, "--prog", "$fb/bin/dos/FMHDFMT.STB") + $hb) }
# Disk NAME BUILD FLAGS RAW: the 2HD image diskimage\NAME.d77 of bin\image\NAME; Disk2d: the 2D boot image; Data2d: a 2D data disk
# (on the 2D boot disks but md10dwbt there is room only for FMHDFMT without the boot code)
function Disk {
    param([string]$Name, [string]$Bld, [string[]]$Flags, [switch]$Raw)
    Run $mk (@('build', "build/image/$Name.img", '--stage0', "bin/$Bld/fmboot.bin", '--msboot', "$src/BOOT/MSBOOT.BIN",
               '--shim', "bin/$Bld/fmbios.bin") + $Flags + @('--tree', "bin/image/$Name"))
    Run $mk @('d77', "build/image/$Name.img", "diskimage/$Name.d77")
    if ($Raw) { Copy-Item "build\image\$Name.img" "diskimage\$Name.img" -Force }
}
function Disk2d {
    param([string]$Name)
    $h = "bin/image/$Name/FMHDFMT.COM"
    if ($Name -ne "md10dwbt" -and (Test-Path $h)) { Copy-Item "$fb/bin/dos/FMHDFMT.STB" $h -Force }
    Run $mk @('build', "build/image/$Name.2d", '--2d', '--stage0', 'bin/unified/fmboot2d.bin', '--msboot', "$src/BOOT/MSBOOT.BIN",
              '--shim', 'bin/unified/fmbios.bin', '--tree', "bin/image/$Name")
    Run $mk @('d77', "build/image/$Name.2d", "diskimage/$Name.d77")
}
function Data2d {
    param([string]$Name)
    Run $mk (@('blank2d', "build/image/$Name.2d") + (Sorted "bin/image/$Name"))
    Run $mk @('d77', "build/image/$Name.2d", "diskimage/$Name.d77")
}

if (-not $NoBios) {
    & "$fb\bld\build.ps1" -Experimental:$Experimental | Out-Null
    Set-Location $fm
}
foreach ($f in "$src\BIOS\IO.SYS", "$src\DOS\MSDOS.SYS", "$src\CMD\COMMAND\COMMAND.COM", "$src\BOOT\MSBOOT.BIN") {
    if (-not (Test-Path $f)) { throw "no $f (cmds\build.ps1)" }
}
if (-not (Test-Path $mk)) { throw "no $mk (86\fm11bios\bld\build.bat)" }
NewDir build\image
NewDir diskimage

if ($Set -eq 'hd') {
    if (-not (Test-Path bin\image\md11xtdv\IO.SYS)) { throw 'no bin\image\md11xtdv (run mkdisks.ps1 without -Set hd first)' }
    HdFmt build/image/FMHDFMT.COM
    # md11hdbt.d77: md11xtdv with FMHDFMT.COM, the floppy that makes the hard disk of a real FM-11 a boot disk
    CopyTree bin\image\md11xtdv bin\image\md11hdbt
    Put @('build\image\FMHDFMT.COM') bin\image\md11hdbt
    Run $mk @('build', 'build/image/md11hdbt.img', '--sector1024', '--stage0', "$fb/bin/unified/fmboot.bin", '--msboot', "$src/BOOT/MSBOOT.BIN",
              '--shim', "$fb/bin/unified/fmbios.bin", '--tree', 'bin/image/md11hdbt')
    Run $mk @('d77', 'build/image/md11hdbt.img', 'diskimage/md11hdbt.d77')
    'mkdisks: done'
    exit 0
}

# bin\msdos: the MS-DOS files of the original build; bin\fm11: the FM-11 programs, FORMAT SYS and the disk tools, the ROM savers
$utils = 'APPEND ASSIGN ATTRIB BACKUP CHKDSK COMP DEBUG DISKCOMP DISKCOPY EDLIN EXE2BIN FC FIND JOIN LABEL MEM MODE MORE NLSFUNC PRINT RECOVER REPLACE RESTORE SHARE SORT SUBST TREE XCOPY'.Split(' ')
$utilFiles = @()
ClearDir bin\msdos
Put @("$src\BIOS\IO.SYS", "$src\DOS\MSDOS.SYS", "$src\CMD\COMMAND\COMMAND.COM") bin\msdos
foreach ($d in $utils) {
    $f = Existing @("$src\CMD\$d\$d.COM", "$src\CMD\$d\$d.EXE") | Select-Object -First 1
    if ($f) { Put @($f) bin\msdos; $utilFiles += "bin\msdos\$((Split-Path $f -Leaf).ToUpper())" }
}
NewDir $common
foreach ($n in 'FM11MODE.COM', 'FMNLS.SYS', 'FMDW.SYS', 'FMANSI.SYS', 'DWTIME.COM', 'FMHD.SYS') { Put @("$fb\bin\dos\$n") $common }
HdFmt bin/fm11/FMHDFMT.COM
Put @("$fb\bin\test\KEYT.COM") $common
$dskimg = "$root\tools\dskimg\bin\FM11"
foreach ($n in 'FORMAT', 'SYS', 'DSKIMG_R', 'DSKIMG_W', 'DSKCPY', 'DSKFMT') { Put @("$dskimg\$n.exe") $common }
$romTools = Existing @('SAVESUB.COM', 'SAVEBIOS.COM', 'RS232T.COM' | ForEach-Object { "$root\machine\fm-11\romsave\bin\dos\$_" })
if ($romTools.Count -ne 3) { throw 'no SAVESUB.COM SAVEBIOS.COM RS232T.COM (machine\fm-11\romsave\bld\build_dos.bat)' }
Put $romTools $common
$romTools = @('SAVESUB.COM', 'SAVEBIOS.COM', 'RS232T.COM' | ForEach-Object { "$common\$_" })
$fmTools = @("$common\FORMAT.EXE", "$common\SYS.EXE")
$dskTools = @("$common\DSKIMG_R.EXE", "$common\DSKIMG_W.EXE", "$common\DSKCPY.EXE", "$common\DSKFMT.EXE")

# the base trees: md11base (1024 byte sectors); -Experimental: md11b512, md11b256
$usys = @((Pick 'bin\msdos-high\IO.SYS' "$src\BIOS\IO.SYS"), (Pick 'bin\msdos-kanji\MSDOS.SYS' "$src\DOS\MSDOS.SYS"),
          (Pick 'bin\msdos-kanji\COMMAND.COM' "$src\CMD\COMMAND\COMMAND.COM"), "$common\FM11MODE.COM", "$common\FMNLS.SYS") +
         $fmTools + @('src\image\base\CONFIG.SYS', 'src\image\base\README.TXT', '..\LICENSE')
function Base {
    param([string]$Name, [string]$Img, [string[]]$Flags, [switch]$Out)
    ClearDir "bin\image\$Img"
    Put ($usys + $utilFiles) "bin\image\$Img"
    NewDir "build\$Name"
    NewDir "bin\$Name"
    Put @("$fb\bin\$Name\fmboot.bin", "$fb\bin\$Name\fmboot2d.bin", "$fb\bin\$Name\fmbios.bin") "bin\$Name"
    Run $mk (@('build', "build/$Name/fm11dos.img", '--stage0', "bin/$Name/fmboot.bin", '--msboot', "$src/BOOT/MSBOOT.BIN",
               '--shim', "bin/$Name/fmbios.bin") + $Flags + @('--tree', "bin/image/$Img"))
    Run $mk @('d77', "build/$Name/fm11dos.img", "build/$Name/fm11dos.d77")
    Copy-Item "build\$Name\fm11dos.img", "build\$Name\fm11dos.d77" "bin\$Name\" -Force
    if ($Out) { Copy-Item "build\$Name\fm11dos.d77" "diskimage\$Img.d77" -Force }
}
Base unified md11base @('--sector1024') -Out
if ($Set -eq 'base') { 'mkdisks: done'; exit 0 }

# bin\vz: VZ Editor (the COM files and AXFM.DEF of 86\VZ-Misc, the other files of 86\VZEditor)
$vzSrc = '..\..\VZEditor'
$vzMisc = '..\..\VZ-Misc'
ClearDir bin\vz
foreach ($n in 'VZUS.COM', 'VZIBMAX.COM', 'VZIBMJ.COM', 'VMAP.COM', 'ZCOPY.COM') { Put @("$vzMisc\bin\$n") bin\vz }
Put @("$vzSrc\VZ-IBM\VZIBM.DEF") bin\vz 'VZUS.DEF'
Join2 @("$vzSrc\VZ-IBM\VZIBMJ.DEF", "$vzMisc\src\AXFM.DEF") 'bin\vz\VZIBMAX.DEF'
Join2 @("$vzSrc\VZ-IBM\VZIBMJ.DEF", "$vzMisc\src\AXFM.DEF") 'bin\vz\VZIBMJ.DEF'
Put @("$vzSrc\VZ-IBM\VZFL.DEF", "$vzSrc\LICENSE") bin\vz
Sjis "$vzSrc\README.md" 'bin\vz\README.MD'
$vzAll = @('VZUS.COM VZUS.DEF VZIBMAX.COM VZIBMAX.DEF VZIBMJ.COM VZIBMJ.DEF VZFL.DEF VMAP.COM ZCOPY.COM LICENSE README.MD'.Split(' ') |
           ForEach-Object { "bin\vz\$_" })

# kkfep, Info-ZIP (only when they are built), the cons samples (only when they are built)
$kkBin = '..\..\kkfep\bin'
$kkFiles = Existing @("$kkBin\KKFEP.COM", "$kkBin\KKFEP.SYS", "$kkBin\KKFEP.TXT", "$kkBin\KKDIC.TXT")
$kkFull = Existing @("$kkBin\KKDIC.DIC")
$kk96 = Existing @("$kkBin\KKD96.DIC")
$izBin = '..\..\infozip\bin'
$izFiles = Existing @("$izBin\UNZIP.EXE", "$izBin\UNZIP.LIC", "$izBin\ZIP.EXE", "$izBin\ZIP.LIC")
$lowUse = 'APPEND.EXE COMP.COM DISKCOMP.COM EXE2BIN.EXE JOIN.EXE NLSFUNC.EXE PRINT.COM RECOVER.COM REPLACE.EXE RESTORE.COM SHARE.EXE SUBST.EXE VZ\VZUS.COM VZ\VZUS.DEF'.Split(' ')
$izDrop = @()
if ($izFiles.Count) { $izDrop = $lowUse }
if (-not $ConsBin) { $ConsBin = "$root\..\cons\bin" }
$consAll = @()
ClearDir bin\cons
foreach ($p in @(@('mines', 'MINES'), @('klondike', 'KLONDI'))) {
    foreach ($v in @(@('pcat', 'P'), @('dosv', 'V'))) {
        $s = "$ConsBin\watcom-$($v[0])-dos16-s\$($p[0]).exe"
        if (Test-Path $s) { $n = "$($v[1])_$($p[1]).EXE"; Put @($s) bin\cons $n; $consAll += "bin\cons\$n" }
    }
}

# Tool NAME BASE CFG KKDIC DROP: the tree of a tool disk = the base without NOTONTOOL, with dskimg, DriveWire, the hard disk
# tools, Info-ZIP, kkfep, VZ\
$hdTools = @("$common\FMHD.SYS", "$common\FMHDFMT.COM")
$toolAdd = $dskTools + @("$common\FMDW.SYS", "$common\FMANSI.SYS", "$common\DWTIME.COM", "$common\KEYT.COM") + $hdTools +
           @('src\image\xtdv\AUTOEXEC.BAT', 'src\image\xtdv\README.TXT')
function Tool {
    param([string]$Name, [string]$From, [string]$Cfg, [string]$Dic, [string[]]$Del)
    $t = "bin\image\$Name"
    CopyTree "bin\image\$From" $t
    Drop $t @('DISKCOPY.COM', 'EDLIN.COM', 'BACKUP.COM')
    Put ($toolAdd + "src\image\$Cfg\CONFIG.SYS") $t
    NewDir "$t\VZ"
    Put $vzAll "$t\VZ"
    if ($kkFiles.Count) { Put $kkFiles $t; Put @("$kkBin\$Dic") $t 'KKDIC.DIC' }
    if ($izFiles.Count) { Put $izFiles $t }
    Drop $t $Del
}
Tool md11xtdv md11base xtdv KKD96.DIC $izDrop
Tool md11wddv md11base wddv KKD96.DIC $izDrop

if ($Set -ne 'disks2d') {
    Disk md11xtdv unified @('--sector1024') -Raw
    Disk md11wddv unified @('--sector1024')
    if ($Experimental) {
        Base unified-512 md11b512 @('--sector512')
        Tool md11x512 md11b512 xtdv KKD64.DIC ($izDrop + @('ZIP.EXE', 'ZIP.LIC'))
        Disk md11x512 unified-512 @('--sector512')
        Base unified-256 md11b256 @()
        Tool md11x256 md11b256 xtdv KKD64.DIC ($lowUse + @('ZIP.EXE', 'ZIP.LIC'))
        Disk md11x256 unified-256 @()
    }

    # dwbt: the boot disk for the DriveWire disk C:; md11_hdd.img has the rest
    ClearDir bin\image\md11dwbt
    Put (@('IO.SYS', 'MSDOS.SYS', 'COMMAND.COM', 'FM11MODE.COM', 'FMNLS.SYS', 'LICENSE' | ForEach-Object { "bin\image\md11base\$_" }) + $hdTools +
         @("$common\FMDW.SYS", "$common\DWTIME.COM", 'src\image\dwbt\CONFIG.SYS', 'src\image\dwbt\AUTOEXEC.BAT',
           'src\image\dwbt\README.TXT')) bin\image\md11dwbt
    Disk md11dwbt unified @('--sector1024')
    CopyTree bin\image\md11dwbt bin\image\md10dwbt
    Disk2d md10dwbt

    # md10base + md10bas2: the base on 2D, the boot disk with the commands below, the rest on the second disk
    CopyTree bin\image\md11base bin\image\md10bas2
    ClearDir bin\image\md10base
    foreach ($n in 'IO.SYS MSDOS.SYS COMMAND.COM CONFIG.SYS README.TXT LICENSE FM11MODE.COM FMNLS.SYS FORMAT.EXE SYS.EXE ASSIGN.COM CHKDSK.COM DEBUG.COM FIND.EXE LABEL.COM MEM.EXE MODE.COM MORE.COM SORT.EXE TREE.COM'.Split(' ')) {
        Move-Item "bin\image\md10bas2\$n" "bin\image\md10base\$n"
    }
    Disk2d md10base
    Data2d md10bas2

    # md11priv (personal, only when src\image\priv exists): md11xtdv without FMNLS.SYS FMANSI.SYS, its own CONFIG.SYS AUTOEXEC.BAT
    if (Test-Path src\image\priv\CONFIG.SYS) {
        CopyTree bin\image\md11xtdv bin\image\md11priv
        Drop bin\image\md11priv @('FMNLS.SYS', 'FMANSI.SYS')
        Put (@('CONFIG.SYS', 'AUTOEXEC.BAT', 'README.TXT' | ForEach-Object { "src\image\priv\$_" }) +
             (Existing @('..\..\lzf\bin\UNLZF.EXE'))) bin\image\md11priv
        Disk md11priv unified @('--sector1024')
    }

    # md11_hdd.img: a hard disk (M2242B, volumes of 30MB and 10MB) that boots, also the DriveWire disk of the others
    # the root: the DOS, CONFIG.SYS AUTOEXEC.BAT README.TXT, LICENSE.TXT; DOS\: the MS-DOS commands; CMDS\: the added commands, their notes (Shift-JIS); VZ\
    $docs = @(@('FM11BIOS', "$fb\doc\usage.md"), @('DSKIMG', "$root\tools\dskimg\README.md"),
              @('ROMSAVE', "$root\machine\fm-11\romsave\README.md"))
    if ($kkFiles.Count) { $docs += , @('KKFEP', '..\..\kkfep\README.md') }
    if ($izFiles.Count) { $docs += , @('INFOZIP', '..\..\infozip\README.md') }
    ClearDir bin\image\dwhddoc
    foreach ($d in $docs) { Sjis $d[1] "bin\image\dwhddoc\$($d[0]).MD" }
    $lic = @(@('MS-DOS 4.0 (DOS\)', 'MIT License', '..\LICENSE'),
             @('FM11MODE FMNLS FMDW DWTIME FMHD FMHDFMT FMC (86/fm11bios)', 'zlib License', "$fb\LICENSE"),
             @('FORMAT SYS DSKIMG_R DSKIMG_W DSKCPY DSKFMT (tools/dskimg)', 'zlib License', "$root\tools\LICENSE"))
    if ($kkFiles.Count) {
        $lic += , @('KKFEP', 'zlib License', "$kkBin\KKFEP.TXT")
        $lic += , @('KKDIC.DIC (the dictionary of KKFEP)', 'the notice of Pubdic+', "$kkBin\KKDIC.TXT", 'sjis')
    }
    if ($izFiles.Count) {
        $lic += , @('UnZip 6.0 (UNZIP.EXE)', 'Info-ZIP license', "$izBin\UNZIP.LIC")
        $lic += , @('Zip 3.0 (ZIP.EXE)', 'Info-ZIP license', "$izBin\ZIP.LIC")
    }
    $lic += , @('VZ Editor (VZ\)', 'BSD 3-Clause License', 'bin\vz\LICENSE')
    if ($consAll.Count) {
        $lic += , @('the samples of cons (P_*.EXE V_*.EXE)', 'Boost Software License 1.0',
                    "$root\tools\drivewire-svr\LICENSE_1_0.txt")
    }
    ClearDir bin\image\dwhdroot
    License 'bin\image\dwhdroot\LICENSE.TXT' $lic
    $hostRoot = @('IO.SYS', 'MSDOS.SYS', 'COMMAND.COM' | ForEach-Object { "bin\image\md11base\$_" }) +
                @('CONFIG.SYS', 'AUTOEXEC.BAT', 'README.TXT' | ForEach-Object { "src\image\hd\$_" }) + @('bin\image\dwhdroot\LICENSE.TXT')
    $hostDos = @('bin\image\md11base\COMMAND.COM') + $utilFiles
    $hostCmds = @("$common\FM11MODE.COM", "$common\FMNLS.SYS") + $fmTools +
                @("$common\FMDW.SYS", "$common\FMANSI.SYS", "$common\DWTIME.COM") +
                $hdTools + $dskTools + $romTools + @("$fb\bin\test\FMC.COM") + $consAll +
                $kkFiles + $izFiles + $kkFull + $kk96 + (Sorted 'bin/image/dwhddoc')
    Sjis 'src\image\msdos\MEMO.TXT' 'bin\image\dwhdroot\MEMO.TXT'
    $hostVz = $vzAll + @('bin\image\dwhdroot\MEMO.TXT')
    $t = 'bin\image\md11_hdd'
    ClearDir $t
    foreach ($d in 'DOS', 'CMDS', 'VZ') { NewDir "$t\$d" }
    Put $hostRoot $t
    Put $hostDos "$t\DOS"
    Put $hostCmds "$t\CMDS"
    Put $hostVz "$t\VZ"
    Run $mk (@('build', 'diskimage/md11_hdd.img', '--hd=M2242B,30') + $hb + @('--tree', 'bin/image/md11_hdd'))
}

if ($Set -eq 'disks2d' -or $Set -eq 'all') {
    # 2D: md10xtdv / md10wddv = the DOS, DriveWire, dskimg without DSKCPY, KKFEP; md10dsk2 (B:) = VZ and the 64KB dictionary;
    # md10dsk3 = FORMAT SYS DSKCPY UNZIP; md10kdic = the full dictionary
    $d2 = 'IO.SYS MSDOS.SYS COMMAND.COM CONFIG.SYS README.TXT LICENSE FM11MODE.COM FMNLS.SYS FMDW.SYS FMANSI.SYS DWTIME.COM FMHD.SYS FMHDFMT.COM DSKIMG_R.EXE DSKIMG_W.EXE DSKFMT.EXE CHKDSK.COM MEM.EXE'.Split(' ')
    if ($kkFiles.Count) { $d2 += @('KKFEP.COM', 'KKFEP.TXT') }
    foreach ($p in @(@('md10xtdv', 'md11xtdv'), @('md10wddv', 'md11wddv'))) {
        ClearDir "bin\image\$($p[0])"
        Put (@($d2 | ForEach-Object { "bin\image\$($p[1])\$_" }) + 'src\image\xtdv2d\AUTOEXEC.BAT') "bin\image\$($p[0])"
        Disk2d $p[0]
    }
    ClearDir bin\image\md10dsk2
    Put $vzAll bin\image\md10dsk2
    if ($kkFiles.Count) { Put @("$kkBin\KKDIC.TXT") bin\image\md10dsk2; Put @("$kkBin\KKD64.DIC") bin\image\md10dsk2 'KKDIC.DIC' }
    Data2d md10dsk2
    ClearDir bin\image\md10dsk3
    Put ($fmTools + "$common\DSKCPY.EXE" + (Existing @("$izBin\UNZIP.EXE", "$izBin\UNZIP.LIC"))) bin\image\md10dsk3
    Data2d md10dsk3
    if ($kkFull.Count) {
        ClearDir bin\image\md10kdic
        Put @("$kkBin\KKDIC.DIC", "$kkBin\KKDIC.TXT") bin\image\md10kdic
        Data2d md10kdic
    }
}
Get-ChildItem diskimage\*.d77, diskimage\*.img | ForEach-Object { '{0,9} {1}' -f $_.Length, $_.Name }
'mkdisks: done'
