#!/bin/sh
# Build a test disk image: the DOS of a variant plus one test program (and optional files).   Run in WSL.
#   test/mkimg.sh OUTDIR NAME [FILE...]
#     OUTDIR  bin/wide (wide-memory variant) or bin/ibm-vram (IBM text VRAM variant), bin/unified-256 (unified, 256 byte sectors: make u256), built before with `make w` / `make i`
#     NAME    86/fm11bios test/asm/NAME.asm is assembled to TEST.COM and put on the disk
#     FILE    more files to put on the disk (e.g. a VZ build and its .DEF files)
#   -> build/work/NAME.2hd   (boot it with test/runimg.ps1)
set -e
F=$(cd "$(dirname "$0")/.." && pwd)            # .../MS-DOS/v4.0-FM11
S=$F/../v4.0/src
T=$F/build/work                                  # build/work (git ignored)
OUTDIR=${1:?usage: mkimg.sh OUTDIR NAME [FILE...]}
NAME=${2:?usage: mkimg.sh OUTDIR NAME [FILE...]}
shift 2
mkdir -p "$T"
make -C "$F/../../fm11bios" "bin/test/$NAME.COM" >/dev/null
cp "$F/../../fm11bios/bin/test/$NAME.COM" "$T/TEST.COM"
"$F/../../fm11bios/cmds/mkfm11dos" build "$T/$NAME.2hd" --stage0 "$F/$OUTDIR/fmboot.bin" --msboot "$S/BOOT/MSBOOT.BIN" \
    --shim "$F/$OUTDIR/fmbios.bin" "${IOSYS:-$S/BIOS/IO.SYS}" "${DOSSYS:-$S/DOS/MSDOS.SYS}" "${CMDCOM:-$S/CMD/COMMAND/COMMAND.COM}" "$T/TEST.COM" "$@"
