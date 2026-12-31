MS-DOS 4.0 for the FM-11 (8088): hard disk and DriveWire disk
The image is used in one of two ways, never in both at the same time.
  hard disk   it boots, as C:; D: is an empty 10MB (HDD0 of the emulator)
  DriveWire   C: of md10dwbt, E: of md11xtdv and md11wddv
              Host: drivewire-svr -s COMn -b 9600 -0 md11_hdd.img
              (-n 2 before -0: the empty 10MB)
The folders (C:, 30MB):
  DOS\   the MS-DOS commands
  CMDS\  FM11MODE, FORMAT, SYS, DSKIMG_R / DSKIMG_W, DSKCPY, DSKFMT, ZIP, UNZIP
         (Info-ZIP), KKFEP and its full dictionary, the other tools, notes (*.MD)
  VZ\    VZ Editor
LICENSE.TXT  the software and its licenses
CONFIG.SYS  the REM FM11= lines choose the configuration (remove the first REM).
            DEVICE=\CMDS\FMDW.SYS: a DriveWire disk (E:)
AUTOEXEC    DWTIME gets the date and time from a DriveWire host, else DATE, TIME
            KKFEP: kana-kanji input (F10 = on / off), the 96KB dictionary
FM11MODE    the text mode: FM11MODE [RAW|437|SJIS|AX|DOSV] [FM] [EX|BS]
Checked only on emulators, not with a hard disk of a real FM-11.
