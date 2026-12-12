#!/bin/sh
# Build a disk image with VZ Editor 1.6 (US build) on the IBM text VRAM variant, to try the editor.   Run in WSL.
#   test/mkvz.sh [OUTDIR]     default bin/ibm-vram; needs VZUS.COM: powershell 86\VZ-Misc\bld\build.ps1 -Hard US
#   -> build/work/vz.2hd      boot it, answer the date/time, then:  vzus memo.txt
set -e
F=$(cd "$(dirname "$0")/.." && pwd)
S=$F/../v4.0/src
T=$F/build/work
V=$F/../../VZEditor
OUTDIR=${1:-bin/ibm-vram}
mkdir -p "$T"
cp "$F/../../VZ-Misc/bin/VZUS.COM" "$T/VZUS.COM"
cp "$V/VZ-IBM/VZIBM.DEF" "$T/VZUS.DEF"
cp "$V/VZ-IBM/VZFLE.DEF" "$V/VZ-IBM/BW.DEF" "$V/VZ-IBM/BLOCK.DEF" "$V/VZ-IBM/PALET.DEF" "$T/"
printf 'hello VZ on FM-11\r\nsecond line\r\n' > "$T/MEMO.TXT"
"$F/../../fm11bios/cmds/mkfm11dos" build "$T/vz.2hd" --stage0 "$F/$OUTDIR/fmboot.bin" --msboot "$S/BOOT/MSBOOT.BIN" \
    --shim "$F/$OUTDIR/fmbios.bin" "$S/BIOS/IO.SYS" "$S/DOS/MSDOS.SYS" "$S/CMD/COMMAND/COMMAND.COM" \
    "$T/VZUS.COM" "$T/VZUS.DEF" "$T/VZFLE.DEF" "$T/BW.DEF" "$T/BLOCK.DEF" "$T/PALET.DEF" "$T/MEMO.TXT"
