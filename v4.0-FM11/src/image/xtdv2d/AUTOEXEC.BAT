@ECHO OFF
DWTIME
IF ERRORLEVEL 1 DATE
IF ERRORLEVEL 1 TIME
PATH A:\;B:\
SET TZ=JST-9
REM -- the second disk of the set (..10dsk2) in B: has VZ and the dictionary
REM -- the third disk (..10dsk3) has FORMAT, SYS, DSKCPY and UNZIP
IF EXIST A:\KKFEP.COM A:\KKFEP B:\KKDIC.DIC /H
