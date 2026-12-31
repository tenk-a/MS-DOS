MS-DOS 4.0 for the FM-11 (8088)
The MS-DOS 4.0 files and commands (LICENSE: MIT, Microsoft) and the FM-11 parts:
the BIOS shim (on the boot tracks), FM11MODE, FMNLS, FORMAT, SYS.
2HD boot: A: B: 2HD, C: D: 2D.   2D boot: A: B: 2D, C: D: 2HD.
2D set: the second disk (md10bas2) has the rest of the commands.
2D: checked only on the emulator Fm11.exe, not on a real FM-11.
CONFIG.SYS  REM FM11=[XT|DOSV|WIDE] [RAW|437|SJIS|AX|DOSV] [FM] [EX|BS]
            The first line that starts with "REM FM11=" chooses the
            configuration (none of XT, DOSV, WIDE: WIDE); "REM REM FM11=..."
            lines are off (remove the first REM to choose one).
FM11MODE    show / set the text mode: FM11MODE [RAW|437|SJIS|AX|DOSV] [FM] [EX|BS]
FMNLS       CHCP 932 (Shift-JIS) and CHCP 437 (DEVICE=FMNLS.SYS in CONFIG.SYS)
FORMAT SYS  for the FM-11 disks (FORMAT A: /S makes a 2HD boot disk)
Date: enter 2026-12-06 (year-month-day)
