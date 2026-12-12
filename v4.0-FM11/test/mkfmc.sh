#!/bin/sh
# Disk images for the FM mode test (86/fm11bios test/asm/fmc.asm: UTF-8, assembled as CP932) with the normal build (make u256: bin/unified-256), run in WSL from the FM11 folder:
#   sh test/mkfmc.sh   ->  build/work/fmcw.2hd (REM FM11=WIDE), fmcx.2hd (REM FM11=XT FM), fmca.2hd (REM FM11=XT AX: FM11MODE SJIS FM / FM11MODE AX by hand)
#   then test\runpages.ps1 -Img build\work\fmcw.2hd -Name fmcw -Cmd 'fmc\r' -Pages 3
set -e
T=build/work
mkdir -p $T
iconv -f UTF-8 -t CP932 ../../fm11bios/test/asm/fmc.asm > $T/fmc.sjis.asm
nasm -f bin -o $T/FMC.COM $T/fmc.sjis.asm
mk() {
    mkdir -p $T/cfg$1
    printf "$2" > $T/cfg$1/CONFIG.SYS
    ../../fm11bios/cmds/mkfm11dos build $T/fmc$1.2hd --stage0 bin/unified-256/fmboot.bin --msboot ../v4.0/src/BOOT/MSBOOT.BIN --shim bin/unified-256/fmbios.bin bin/msdos-high/IO.SYS bin/msdos-kanji/MSDOS.SYS bin/msdos-kanji/COMMAND.COM \
        $T/cfg$1/CONFIG.SYS bin/fm11/FM11MODE.COM bin/fm11/FMNLS.SYS $T/FMC.COM 2>&1 | tail -1 | cut -c1-100
}
mk w 'REM FM11=WIDE\r\nDEVICE=FMNLS.SYS\r\n'
mk x 'REM FM11=XT FM\r\nDEVICE=FMNLS.SYS\r\n'
mk a 'REM FM11=XT AX\r\nDEVICE=FMNLS.SYS\r\n'
