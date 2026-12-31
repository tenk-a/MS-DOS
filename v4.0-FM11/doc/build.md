# FM-11 MS-DOS 4.0 のビルド

この MS-DOS リポジトリ単体ではFM-11用のビルドできず、
github.com/tenk-a/fm-7-11-misc を fm-7-11-misc でチェックアウト、
そこの `86/MS-DOS` に置いて作るようになっている。  
※ FM-11 関係共通のソースやツールはそちらに置かれている。

実際の ディスク・イメージ作成は、fm-7-11-misc 側のビルドバッチ
を用いている（MS-DOSフォルダ側のスクリプトが呼ばれる）

ツールの入れ方と、全部をまとめて作る手順 (`cmds\all.bat`) は、
fm-7-11-misc の `doc/build_msdos.md`。

## ツール
- DOS 本体 (IO.SYS、MSDOS.SYS、COMMAND.COM、MSBOOT.BIN、コマンド) のビルド:
  Windows の PowerShell と DOSBox-X。元のツリー (`../v4.0/src`) を、
  その中の 16 ビットのツール (`src/TOOLS` の MASM、LINK、NMAKE、
  C コンパイラ) で作る。
  DOSBox-X の場所は `-DosBox` で渡す。
- ディスクイメージ: Windows の PowerShell、NASM、MinGW-w64 の g++
  (PATH に置く)。
- fm-7-11-misc の `86/fm11bios` (ステージ 0、BIOS シム、FM11MODE、FMNLS、
  FMDW.SYS、DWTIME、mkfm11dos)。
  `cmds\mkdisks.ps1` がそちらの `bld\build.ps1` を呼ぶ。
- ディスクに入れるもの。先に作っておく (無いと止まる):
  `tools/dskimg` の FM-11 用 (FORMAT、SYS、`DSKIMG_R/W` `DSKCPY` `DSKFMT`。
  Open Watcom v2 で `bld\build.bat FM11`)、
  `machine/fm-11/romsave` の `bld\build_dos.bat`。
- ホスト側のツール `dskcnv.exe` は fm-7-11-misc の `cmds/` にあるものを使う
  (`tools/dskcnv` を作って `tools\init.bat`)。
- VZ Editor は `86/VZ-Misc` でビルドしたもの
  (`bld\build.ps1 -Hard IBMAX|IBMJ|US|TOOLS`) と、
  `86/VZEditor` の定義ファイルを入れる。無いと止まる。
- 次のビルド結果は、あればツール入りのディスクに入る:
  `86/kkfep`、`86/infozip` (ZIP、UNZIP)。

## ビルド
```
cmds\build.ps1          DOS 本体 (PowerShell。DOSBox-X の上で作る)
cmds\build-kj.ps1       bin/msdos-kanji/  日本語対応の MSDOS.SYS と COMMAND.COM
cmds\build-hi.ps1       bin/msdos-high/   DOS を RAM の上端へ移せる IO.SYS
cmds\mkdisks.ps1        ディスクイメージ (diskimage/)。2D は md10base の組と md10dwbt だけ
cmds\mkdisks.ps1 -Set disks2d   ほかの 2D のディスクイメージ
cmds\mkdisks.ps1 -Set base      diskimage/md11base.d77 だけ
cmds\mkdisks.ps1 -Set hd        diskimage/md11hdbt.d77 だけ
```
- `-Set hd` は、先に `mkdisks.ps1` が作った `bin/image/md11xtdv` を使う。
  `FMHDFMT.COM` もここで作る (`build/image/`)。
- `cmds/build.ps1` は、ソースの行末が CRLF でないと通らない
  (`git clone -c core.autocrlf=true`)。
- `bin/msdos-kanji/` と `bin/msdos-high/` は、あれば `mkdisks.ps1` が使う。
- `mkdisks.ps1` は `86/fm11bios` のシムを作り直してから、
  イメージを全部作り直す。`-NoBios` でシムを作り直さない。

次の make は、Linux の make、g++、nasm で作るとき
(シムの構成を変えた版、試験用)。

| make                | 出力                                                                           |
|---------------------|--------------------------------------------------------------------------------|
| `make` (= `make u`) | 1024 バイトセクタの起動ディスク `bin/unified/fm11dos.d77`                      |
| `make u0` `u1` `u2` | シムの既定の構成を変えたもの `bin/unified-wide/` `unified-dosv/` `unified-xt/` |
| `make w` `make i`   | 構成をコンパイル時に決めた版 `bin/wide/` `bin/ibm-vram/` (試験用)              |
| `make tools`        | 試験プログラム (`86/fm11bios` の `bin/test/NAME.COM`)                          |
| `make clean`        | `bin/msdos-kanji/` `bin/msdos-high/` `bin/fm11/` 以外を消す                    |

- 別の定義のシム:
  `make NAME=vm CONFLAGS=... build/vm/fmbios.bin build/vm/fmboot.bin` のように
  ターゲットを書く。`CONFLAGS=-DCON_SERIAL` は RS-232C だけ、
  `-DCON_SUB` はサブ CPU の画面とキーだけ (既定は両方)。
  `-DTRACE2` / `-DTRACE` でシムの動作を表示する。

## フォルダ
- `cmds/` DOS 本体のビルドと、エミュレーター Fm11.exe の操作の
  スクリプト (`*.ps1`)
- `src/image/<イメージ名>/` 各イメージ用の CONFIG.SYS や README.TXT の元
- `test/` 試験用のイメージ作りと simdos
- `bin/` 成果物

  | フォルダ              | 内容                                                        |
  |-----------------------|-------------------------------------------------------------|
  | `msdos/`              | MS-DOS 4.0 のファイル一式 (元ソースのビルド結果の写し)      |
  | `fm11/`               | FM-11 用のコマンド (`86/fm11bios` と `tools/dskimg` の写し) |
  | `msdos-kanji/`        | 日本語対応の `MSDOS.SYS` `COMMAND.COM`                      |
  | `msdos-high/`         | DOS を RAM の上端へ移せる `IO.SYS`                          |
  | `image/<イメージ名>/` | 各ディスクイメージに詰める前のファイル                      |
  | `unified/` ほか       | シムと `fm11dos.d77` (上の表)                               |

- `build/` 途中の作業、`diskimage/` ディスクイメージ
  (中身は `diskimage/README.md`)

## 試験
- エミュレーター Fm11.exe (8088 で起動) で動かす:
  `cmds\run.ps1 -Img <イメージ>`。`cmds\fm11.ps1` が Fm11.exe を作業用の
  フォルダへ写して使う (置き場所は環境変数 `FM11_HOME`)。
- 起動してコマンドを打ち、画面を保存する:
  `test\runimg.ps1 -Img <イメージ> -Name <名前> -Cmds
  @('2026-10-23\r','\r','dir\r') [-Vk 0x70]` → `build\work\<名前>.png`。
  ページ送りは `test\runpages.ps1`。
- 小さな .COM を載せたディスク: `test/mkimg.sh bin/unified-256 NAME`
  (`86/fm11bios/test/asm/NAME.asm` が TEST.COM になる)。
  環境変数 `IOSYS` `DOSSYS` `CMDCOM` で DOS を差し替える
  (付けないと日付が mm-dd-yy の素の DOS)。
- 試験プログラム (`86/fm11bios/test/asm`): `vt`、`bda`、
  `kjt` / `kjm` (漢字とモード)、`dosv`、`c40`、`bgcol`、`romchk`、`ffm`、
  `fmc` (FM モード。
  `test/mkfmc.sh` が WIDE / `XT FM` / `XT AX` のイメージを作る)
  ほか。
- VZ Editor を載せたディスク: `test/mkvzax.sh` (AX 版)、
  `test/mkvzj.sh` (DOS/V 版)、`test/mkvz.sh` (US 版)。
- ソフトウェア模型 `test/simdos.c` (`make build/tools/simdos`。
  Unicorn (libunicorn-dev) が要る):
  Unicorn の 8086 でブートを動かす
  (`--log` `--ips` `--stack` `--brk` `--trace-at` `--catch` `--dump` `--ref`)。
  サブ CPU の MOVE と 2D の FDC は無い。WIDE 構成と RAM が少ないときの
  確認に向く。
