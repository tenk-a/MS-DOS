# PC/XT-style MS-DOS 4.0 for the FM-11 EX/BS

MS-DOS 4.0 の FM-11 EX/BS 移植版。  
IBM PC の ROM BIOS の代わりをする小さな常駐部 (BIOS シム) の上で、
MS-DOS 4.0 がほぼそのまま動く。

- IBM のテキスト VRAM (B800h) と同じ画面、AX 風の Shift-JIS の表示、
  DOS/V の簡易 API (INT 10h AH=FEh/FFh) が使える。
- ドライブは 2HD と 2D のフロッピー、RS-232C 経由の DriveWire のディスク、
  ハードディスク。
  2D とハードディスクは、エミュレータ (Fm11.exe) だけで確かめた。

使い方は [MANUAL.md](MANUAL.md)。

## 要るもの
- 8088 ボードのある FM-11。2HD か 2D のフロッピーのどちらかから起動する。
- メモリが多いほど選べる構成が増える
  (256KB 以下は `WIDE` だけ。`XT` の構成は 768KB 以上)。

## ディスクイメージ
`diskimage/` に d77 形式で作る。`md11` が 2HD、`md10` が 2D。
中身は [diskimage/README.md](diskimage/README.md)。

| 名前                  | 内容                                                                             |
|-----------------------|----------------------------------------------------------------------------------|
| `md11base` `md10base` | 基本。MS-DOS 4.0 と FM-11 のモード切り替えツール                                 |
| `md11xtdv`            | ツール入り (VZ Editor、かな漢字変換、ZIP など)。XT + DOS/V で起動                |
| `md11wddv`            | ツール入り。広いメモリ + DOS/V で起動                                            |
| `md11_hdd.img`        | 起動できるハードディスク (30MB + 10MB、全部入り)。`drivewire-svr` にも流用できる |
| `md11dwbt` `md10dwbt` | ホストの DriveWire のディスクを C: にして使う起動ディスク                        |

## 入れ方
- エミュレーターには d77 をそのまま入れる。
  2D から起動すると A: B: が 2D、C: D: が 2HD になる。
- 実機では、d77 をディスクへ書けるツールで 2HD (または 2D) のディスクに書く。  
  例えば  
  > dskimg_w イメージ名.d77 ドライブ:  

  実機で確かめたのは 5 インチの 2HD だけ。
- DOS が動いてからは、`FORMAT A: /S` で起動ディスクを作れる。
  `DSKCPY` でディスクをまるごと複製でき、`DSKIMG_W` でイメージファイルから
  ディスクを作れる。

## 起動
- 起動時に日付 (`年-月-日`、例 `2026-11-27`) と時刻を聞かれる。  
  DriveWire のホストがつながっていれば `DWTIME` がホストの時刻を入れる。
- 画面とメモリの構成は CONFIG.SYS の `REM FM11=` 行で選ぶ
  (`REM FM11=XT AX` など)。
- 文字モードは `FM11MODE` か `CHCP 932` / `CHCP 437` (`DEVICE=FMNLS.SYS`) で
  切り替える。

## 制限
- 文字色は 16 色、背景色は 1 色。点滅は出ない。
- プリンタ (INT 17h) は無い。
- PC のハードウェアを直接操作するプログラムは動かない。

## ライセンス
MS-DOS 4.0 は MIT (Microsoft。`../LICENSE`)。
付属のツールのライセンスは、ディスクの中の各ファイルにある。

## 関連文書
- 使い方: [MANUAL.md](MANUAL.md)
- ビルド: [doc/build.md](doc/build.md)
- 内部の作り: [doc/tec_memo.md](doc/tec_memo.md)
- BIOS シムと共通のコマンド: fm-7-11-misc の `86/fm11bios`
