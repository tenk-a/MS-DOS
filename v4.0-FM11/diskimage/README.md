# diskimage

FM-11 (8088) 用 MS-DOS 4.0 のディスクイメージ。
名前と組みは fm-7-11-misc の `doc/diskimage.md` に従う
(`md` + 機種 `11` = 2HD / `10` = 2D + 内容)。形式は d77。
`cmds\mkdisks.ps1` が作る。2D は `md10base` `md10bas2` `md10dwbt` だけ作り、
ほかの 2D は `cmds\mkdisks.ps1 -Set disks2d` で作る。
詰める前のファイルは `bin/image/<名前>/` にある。

| 名前                                          | 内容                                                                                                       |
|-----------------------------------------------|------------------------------------------------------------------------------------------------------------|
| `md11base`                                    | 基本。MS-DOS 4.0 そのものと FM-11 のモード調整ツール。2HD、1024 バイトセクタ。`make` (= `make u`) でも作る |
| `md10base` `md10bas2`                         | `md11base` の 2D 版 2 枚組。2 枚目は残りのコマンド (起動しない)                                            |
| `md11xtdv`                                    | ツール入り、XT + DOS/V で起動。2HD、1024 バイトセクタ。生イメージ `md11xtdv.img` も作る                    |
| `md11wddv`                                    | ツール入り、広いメモリ + DOS/V で起動。2HD                                                                 |
| `md10xtdv` `md10wddv` + `md10dsk2` `md10dsk3` | ツール入りの 2D 版 3 枚組。2 枚目 `md10dsk2` と 3 枚目 `md10dsk3` (起動しない、両方で共通) は B: に入れる  |
| `md11dwbt` `md10dwbt`                         | ホストの DriveWire を C: にして使う起動ディスク (2HD / 2D)                                                 |
| `md11dwhd.img`                                | `dwbt` 用のホスト側イメージ (30MB、FAT12、`mkdwdisk` の既定の形)。全部入り                                 |
| `md10kdic`                                    | kkfep の全部入りの辞書 `KKDIC.DIC` (292KB) と `KKDIC.TXT` の 2D (起動しない)。EDR-DOS でも使える           |

2D から起動すると A: B: = 2D、C: D: = 2HD。
Fm11.exe で 2D から起動するには、2HD を入れないか DIP を DFh にする。

## 中身

**base** (`src/image/base`):
- `IO.SYS` `MSDOS.SYS` `COMMAND.COM`
  (`bin/msdos-high` `bin/msdos-kanji` があれば日本語対応版)
- DOS のコマンド: APPEND ASSIGN ATTRIB BACKUP CHKDSK COMP DEBUG DISKCOMP
  DISKCOPY EDLIN EXE2BIN FC FIND JOIN LABEL MEM MODE MORE NLSFUNC PRINT RECOVER
  REPLACE RESTORE SHARE SORT SUBST TREE XCOPY
- FM-11 用: `FORMAT.EXE` `SYS.EXE`
  (元の FORMAT と SYS は FM-11 のディスクを扱えない)、
  `FM11MODE.COM` (文字モード) `FMNLS.SYS` (CHCP)
- `CONFIG.SYS` (選べる構成を `REM REM FM11=...` で並べたもの。
  XT + DOS/V が有効)、`README.TXT`、`LICENSE` (MS-DOS、MIT)
- `AUTOEXEC.BAT` は無い (DOS が DATE と TIME を聞く)
- 入れていない元のコマンド: FDISK、FASTOPEN (固定ディスク)、
  KEYB (PC のキーボード)、GRAFTABL GRAPHICS (CGA とプリンタ)、
  IFSFUNC FILESYS (FM-11 用の IFS ドライバが無い)
- 2D 版の 1 枚目は OS、CONFIG.SYS、README.TXT、LICENSE、FM11MODE、FMNLS、
  FORMAT、SYS と ASSIGN CHKDSK DEBUG FIND LABEL MEM MODE MORE SORT TREE。
  残りは 2 枚目

**xtdv / wddv** (`src/image/xtdv` `wddv`): base から DISKCOPY EDLIN BACKUP を
抜き、次を足したもの (`FORMAT.EXE` `SYS.EXE` は base のまま入っている)。
- `FMDW.SYS` (DriveWire のディスク E:、CONFIG.SYS で有効)、
  `DWTIME.COM` と `AUTOEXEC.BAT` (ホストから日付と時刻、
  答えがなければ DATE TIME)
- `DSKIMG_R.EXE` `DSKIMG_W.EXE` `DSKCPY.EXE` `DSKFMT.EXE`
  (ディスク ⇔ イメージファイル、コピー、フォーマット)
- `KEYT.COM` (実機のキーボードのポートを見る。2HD 版だけ)
- かな漢字変換 (`86/kkfep` がビルドしてあるとき): `KKFEP.COM` `KKFEP.SYS`、
  許諾 `KKFEP.TXT` (zlib) と `KKDIC.TXT`、辞書 `KKDIC.DIC` (96KB 版)。
  AUTOEXEC.BAT が `KKFEP /H` で常駐させる
  (EMS に入るときは、辞書も本体も EMS に置く)
- Info-ZIP (`86/infozip` がビルドしてあるとき):
  `ZIP.EXE` (Zip 3.0) `UNZIP.EXE` (UnZip 6.0)、許諾 `ZIP.LIC` `UNZIP.LIC`。
  AUTOEXEC.BAT が `SET TZ=JST-9` を入れる。
  入れるために 2HD 版は VZUS と APPEND COMP DISKCOMP EXE2BIN JOIN NLSFUNC PRINT
  RECOVER REPLACE RESTORE SHARE SUBST を抜く
- `VZ\`: VZ Editor (`VZIBMJ` `VZIBMAX` と DEF、`VZFL.DEF`、`VMAP` `ZCOPY`、
  `LICENSE`、`README.MD`。`VZUS` は 2D 版だけ)。PATH に入っている
- 2D 版: 1 枚目は OS、CONFIG.SYS、README.TXT、LICENSE、FM11MODE、FMNLS、
  FMDW.SYS、FMANSI.SYS、DWTIME、DSKIMG_R/W、DSKFMT、CHKDSK、MEM、KKFEP.COM、
  KKFEP.TXT と 2D 用の AUTOEXEC.BAT (`src/image/xtdv2d`。
  PATH A:\;B:\、`KKFEP B:\KKDIC.DIC`)。2 枚目 `md10dsk2` は VZ 一式 (ルート) と
  辞書 64KB 版。3 枚目 `md10dsk3` は `FORMAT.EXE` `SYS.EXE` `DSKCPY.EXE`
  `UNZIP.EXE` `UNZIP.LIC` (ZIP は入らない)

**dwbt** (`src/image/dwbt`): OS、`FM11MODE` `FMNLS` `FMDW.SYS` `DWTIME`、
`CONFIG.SYS`
(`REM FM11=XT DOSV FD2`: FD2 で起動した側の FDC の 2 台だけにして DriveWire を
C: にする)、`AUTOEXEC.BAT` (ホストが答えれば PATH A:\;C:\DOS;C:\CMDS;C:\VZ、
答えなければ DATE TIME)、`README.TXT`、`LICENSE`。

**md11dwhd.img**: 次のフォルダに分けて入れる。
ホストは `drivewire-svr -s COMn -b 9600 -0 md11dwhd.img`。

| 場所    | 中身                                                                                                                                                                                                                                                                               |
|---------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| ルート  | dwbt の `README.TXT`、`LICENSE.TXT` (入っているソフトとライセンス)                                                                                                                                                                                                                 |
| `DOS\`  | COMMAND.COM と MS-DOS のコマンド全部                                                                                                                                                                                                                                               |
| `CMDS\` | 足したコマンド: FM11MODE FMNLS FMDW.SYS DWTIME、FORMAT SYS、DSKIMG 一式、ZIP UNZIP (Info-ZIP)、SAVESUB SAVEBIOS RS232T FMC、cons の見本 (`P_*.EXE` `V_*.EXE`)、KKFEP と全部入りの辞書 `KKDIC.DIC`、そのライセンス文 (`ZIP.LIC` `UNZIP.LIC` `KKFEP.TXT` `KKDIC.TXT`)、説明 (`*.MD`) |
| `VZ\`   | VZ Editor (その `LICENSE` も)、`MEMO.TXT`                                                                                                                                                                                                                                          |

`CMDS\` の説明は `FM11BIOS.MD` `DSKIMG.MD` `ROMSAVE.MD` `KKFEP.MD` `INFOZIP.MD`
(fm-7-11-misc の各 `README.md` を Shift-JIS にしたもの)。
`LICENSE.TXT` は、入っているソフトの名前とライセンスの一覧に続けて、
それぞれのライセンス文を並べたもの (Shift-JIS)。

**priv** (`src/image/priv`): `md11xtdv` の中身から `FMNLS` `FMANSI.SYS` を抜き
(`CONFIG.SYS` にもその行は無い)、priv 用の `CONFIG.SYS` `AUTOEXEC.BAT`
`README.TXT` にしたもの。KKFEP は入っているが常駐させない (メモリを空けるため。
`KKFEP` と打てば入る)。
- `UNLZF.EXE` (`86/lzf/bin`。`.lzf` アーカイブの展開)
- Micropolis は入れない。DriveWire のドライブ (E:) に `86/micropolis` の
  配布フォルダ `bin/pkg/MPOLFM11` を置いて、そこから動かす

## CONFIG.SYS
シムは、ファイル先頭 512 バイトの中で、行頭が `REM FM11=` の最初の行を使う。
`REM REM FM11=...` のように REM を重ねた行は無視するので、
先頭の `REM ` を消せばその行が有効になる (有効な行は 1 つだけにする)。
書き方は `MANUAL.md`。