#!/bin/sh
# Disk images with VZ Editor DOS/V (86\VZ-Misc\bld\build.ps1 -Hard IBMJ) of the normal build: vzja.2hd = REM FM11=XT DOSV (the VRAM at BC00h), vzjb.2hd = REM FM11=DOSV DOSV (the wide memory, VRAM below the shim).  Run in WSL.
cd "$(dirname "$0")/.."
T=build/work
V=../../VZEditor
M=../../VZ-Misc
cp $M/bin/VZIBMJ.COM $T/VZIBMJ.COM
cat $V/VZ-IBM/VZIBMJ.DEF $M/src/AXFM.DEF > $T/VZIBMJ.DEF
cp $V/VZ-IBM/VZFL.DEF $T/VZFL.DEF
printf 'vzibmj memo.txt\r\n' > $T/T.BAT
for c in a b; do
  mkdir -p $T/cfg$c
  if [ $c = a ]; then printf 'REM FM11=XT DOSV\r\nDEVICE=FMNLS.SYS\r\n' > $T/cfg$c/CONFIG.SYS; else printf 'REM FM11=DOSV DOSV\r\nDEVICE=FMNLS.SYS\r\n' > $T/cfg$c/CONFIG.SYS; fi
  $PWD/../../fm11bios/cmds/mkfm11dos build $T/vzj$c.2hd --stage0 bin/unified-256/fmboot.bin --msboot ../v4.0/src/BOOT/MSBOOT.BIN --shim bin/unified-256/fmbios.bin bin/msdos-high/IO.SYS bin/msdos-kanji/MSDOS.SYS bin/msdos-kanji/COMMAND.COM $T/cfg$c/CONFIG.SYS bin/fm11/FM11MODE.COM bin/fm11/FMNLS.SYS $T/VZIBMJ.COM $T/VZIBMJ.DEF $T/VZFL.DEF $T/MEMO.TXT $T/T.BAT 2>&1 | tail -1 | cut -c1-60
done
