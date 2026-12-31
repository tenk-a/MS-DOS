MS-DOS 4.0 for the FM-11 (8088): DOS/V boot disk with the tools
CONFIG.SYS  the REM FM11= lines choose the configuration (remove the first REM).
            DEVICE=FMDW.SYS: the DriveWire disk E: (put REM before it to drop it)
            DEVICE=FMANSI.SYS: the console with the $FF commands, PC-98 ESC
AUTOEXEC    DWTIME sets the date and time from a DriveWire host, else DATE, TIME
FM11MODE    the text mode: FM11MODE [RAW|437|SJIS|AX|DOSV] [FM] [EX|BS]
FMNLS       CHCP 932 (Shift-JIS) and CHCP 437
KEYT        a check of the keyboard ports: press keys for 30 seconds
DSKIMG_R / DSKIMG_W  disk <-> image file    DSKCPY / DSKFMT  disk copy / format
            (no arguments: the usage)  e.g. read B: into E:  DSKIMG_R -dE:\ B:
FORMAT / SYS  for the FM-11 disks (2D: these and DSKCPY on the third disk)
ZIP / UNZIP   Info-ZIP Zip 3.0, UnZip 6.0; ZIP.LIC, UNZIP.LIC: their licenses
            (2D: UNZIP only, on the third disk)
KKFEP       kana-kanji input (AUTOEXEC.BAT starts it; F10 = on / off)
            KKFEP.TXT: its license (zlib), KKDIC.TXT: the dictionary's
VZ          VZ Editor: VZIBMJ (DOS/V), VZIBMAX (AX), VZUS (1 byte, 2D only),
            VMAP (the memory map), ZCOPY (the file copy). Its LICENSE, README.MD.
            2HD: in VZ\.  2D: the second disk (md10dsk2) in B:, with KKDIC.DIC.
To make room the 2HD disks leave out VZUS and APPEND COMP DISKCOMP EXE2BIN
JOIN NLSFUNC PRINT RECOVER REPLACE RESTORE SHARE SUBST (they are on the base
disk).
LICENSE     MS-DOS 4.0: MIT (Microsoft)
Date: enter 2026-12-06 (year-month-day)
HARD DISK   DEVICE=FMHD.SYS in CONFIG.SYS (remove its REM) adds it as a drive.
            FMHDFMT 0 formats a new disk: ALL DATA ON IT IS LOST.
            Checked only on the emulator Fm11.exe, not on a real FM-11.
2D DISKS    checked only on the emulator Fm11.exe, not on a real FM-11.
