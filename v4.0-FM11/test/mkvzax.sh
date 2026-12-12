#!/bin/sh
# Disk image of the normal build (make u256: bin/unified-256) with VZ Editor AX (86\VZ-Misc\bld\build.ps1 -Hard IBMAX) and a CONFIG.SYS that starts the AX mode:
#   REM FM11=XT AX / DEVICE=FMNLS.SYS.  Run in WSL.  -> build/work/vzax.2hd   (boot it, answer the date 2026-10-24 and the time, then: vzibmax memo.txt)
cd "$(dirname "$0")/.."
T=build/work
V=../../VZEditor
M=../../VZ-Misc
mkdir -p $T/cfgax
printf 'REM FM11=XT AX\r\nDEVICE=FMNLS.SYS\r\n' > $T/cfgax/CONFIG.SYS
cp $M/bin/VZIBMAX.COM $T/VZIBMAX.COM
cp $V/VZ-IBM/VZFL.DEF $T/VZFL.DEF
cat $V/VZ-IBM/VZIBMJ.DEF $M/src/AXFM.DEF > $T/VZIBMAX.DEF   # the install batch of VZ does the same: VZIBMJ.DEF + AX.DEF
printf 'vzibmax memo.txt\r\n' > $T/T.BAT
$PWD/../../fm11bios/cmds/mkfm11dos build $T/vzax.2hd --stage0 bin/unified-256/fmboot.bin --msboot ../v4.0/src/BOOT/MSBOOT.BIN --shim bin/unified-256/fmbios.bin bin/msdos-high/IO.SYS bin/msdos-kanji/MSDOS.SYS bin/msdos-kanji/COMMAND.COM $T/cfgax/CONFIG.SYS bin/fm11/FM11MODE.COM bin/fm11/FMNLS.SYS $T/VZIBMAX.COM $T/VZIBMAX.DEF $T/VZFL.DEF $T/MEMO.TXT $T/T.BAT 2>&1 | tail -1 | cut -c1-70
