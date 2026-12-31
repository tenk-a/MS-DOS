#!/bin/sh
# FMDW.SYS in simdos with its DriveWire server: copy a 40 KB file C: -> C: (simdos has no 2D drives: the DriveWire disk is C:), check the copy.  WSL, after make u256 (the shim) and make u (FMDW.SYS).
#   sh test/dwtest.sh [simdos options: --dwdrop N (the N-th read answer loses a byte), --dwfault N (E$CRC on the first N reads)]
#   DWOPT="-g fat12:4m -C 32k" sh test/dwtest.sh   the host disk of other sizes (dskcnv options)
#   FMDWSRC=old.asm sh test/dwtest.sh          another FMDW.SYS source (default: 86/fm11bios/src/fmdwsys.asm)
#   RETRYT=1 sh test/dwtest.sh ...              copy with RETRYT.COM (its INT 24h answers Retry) instead of COPY
set -e
F=$(cd "$(dirname "$0")/.." && pwd)
W=${DWW:-$F/build/dwtest}
M=$F/../../../cmds/dskcnv
S=$F/../v4.0/src
B=$F/bin/unified-256
rm -rf $W
mkdir -p $W
printf 'REM FM11=XT RAW\r\nDEVICE=FMDW.SYS\r\nFILES=20\r\n' > $W/CONFIG.SYS
CMD='copy c:big.bin c:big2.bin'
EXTRA=
if [ -n "$RETRYT" ]; then nasm -f bin -o $W/RETRYT.COM $F/test/retryt.asm; CMD='retryt > c:rt.txt'; EXTRA=$W/RETRYT.COM; fi
printf '@echo off\r\n%s\r\necho DWTEST END\r\n' "$CMD" > $W/AUTOEXEC.BAT
awk 'BEGIN { for (i = 0; i < 40000; i++) printf "%c", 32 + (i * 7 + int(i / 251)) % 95 }' > $W/BIG.BIN
$M new -q -X dos ${DWOPT:--g fat12} $W/dw.img $W/BIG.BIN
nasm -f bin -o $W/FMDW.SYS ${FMDWSRC:-$F/../../fm11bios/src/fmdwsys.asm}
$F/../../fm11bios/cmds/mkfm11dos build $W/boot.img --stage0 $B/fmboot.bin --msboot $S/BOOT/MSBOOT.BIN --shim $B/fmbios.bin \
    $S/BIOS/IO.SYS $S/DOS/MSDOS.SYS $S/CMD/COMMAND/COMMAND.COM $W/CONFIG.SYS $W/AUTOEXEC.BAT $W/FMDW.SYS $EXTRA > /dev/null
make -s -C $F build/tools/simdos
$F/build/tools/simdos $W/boot.img --dw $W/dw.img --dwsave $W/dw-after.img --max 900000000 --stop-idle 200 "$@" > $W/out.txt 2>&1 || true
grep -a "^stopped\|^DriveWire :" $W/out.txt | cut -c1-200
grep -a -o "[A-Za-z ,]*error[A-Za-z :,]*\|Abort[A-Za-z ,?]*\|DWTEST END" $W/out.txt | head -8
$M x -q -d$W $W/dw-after.img BIG2.BIN > /dev/null 2>&1 || true
if [ -n "$RETRYT" ] && $M x -q -d$W $W/dw-after.img RT.TXT > /dev/null 2>&1; then tr -d '\r' < $W/RT.TXT; fi
if cmp -s $W/BIG.BIN $W/BIG2.BIN; then echo "copy: same"; else echo "copy: DIFFERENT or missing"; fi
