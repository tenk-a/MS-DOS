# PC/XT-style MS-DOS 4.0 for the FM-11 EX/BS (8088)

MS-DOS 4.0 の FM-11 EX/BS (8088) 移植版。  
起動ディスクから、IBM PC の ROM BIOS の代わりをする小さな常駐部 (BIOS シム) が
読み込まれ、その上で MS-DOS 4.0 の IO.SYS / MSDOS.SYS /
COMMAND.COM がほぼそのまま動く。

- 画面は IBM のテキスト VRAM (B800h) と同じ使い方ができる。
  AX 風の Shift-JIS の表示 (漢字は漢字 ROM から描く) と、
  DOS/V の簡易 API (INT 10h AH=FEh/FFh) がある。
- ドライブは 2HD と 2D のフロッピー、RS-232C 経由の DriveWire のディスク。
- 起動時の表示は `PC/XT-style DOS for FM-11`。

使い方は [MANUAL.md](MANUAL.md)。

## 要るもの
- 8088 ボードのある FM-11。2HD か 2D のフロッピーのどちらかから起動する。
- メモリが多いほど選べる構成が増える
  (256KB 以下は `WIDE` だけ。`XT` の構成は 768KB 以上)。

## ディスクイメージ
`diskimage/` に d77 形式で作る。名前は `md` + `11` (2HD) / `10` (2D) + 内容。
中身は [diskimage/README.md](diskimage/README.md)。

| 名前                    | 内容                                                              |
|-------------------------|-------------------------------------------------------------------|
| `md11base` (`md10base`) | 基本。MS-DOS 4.0 と FM-11 のモード切り替えツール                  |
| `md11xtdv` (`md10xtdv`) | ツール入り (VZ Editor、かな漢字変換、ZIP など)。XT + DOS/V で起動 |
| `md11wddv` (`md10wddv`) | ツール入り。広いメモリ + DOS/V で起動                             |
| `md11dwbt` (`md10dwbt`) | ホストの DriveWire のディスクを C: にして使う起動ディスク         |

2D は `md10base` と `md10dwbt` だけ作ってある。
ほかの 2D は `cmds\mkdisks.ps1 -Set disks2d` で作る (`doc/build.md`)。

## 入れ方
- エミュレーターには d77 をそのまま入れる。
  2D から起動すると A: B: が 2D、C: D: が 2HD になる。
- 実機では、d77 をディスクへ書けるツールで 2HD (または 2D) のディスクに書く。  
  例えば  
  > dskimg_w -1 -f=2hd1024 イメージ名.d77 ドライブ:  
- DOS が動いてからは、`FORMAT A: /S` で起動ディスクを作れる。
  `DSKCPY` でディスクをまるごと複製でき、`DSKIMG_W` でイメージファイルから
  ディスクを作れる。

## 起動
- 時計がないので、起動時に日付 (`年-月-日`、例 `2026-11-27`) と時刻を聞かれる。  
  DriveWire のホストがつながっていれば `DWTIME` がホストの時刻を入れる。
- 画面とメモリの構成は CONFIG.SYS の `REM FM11=` 行で選ぶ。

  ```
  REM FM11=XT AX
  ```

  | 構成   | 内容                                                       |
  | ------ | ---------------------------------------------------------- |
  | `XT`   | B800h の VRAM、AX 風 Shift-JIS、DOS/V API、EMS。通常はこれ |
  | `DOSV` | 広いメモリ (約 988KB) + DOS/V 方式の仮想 VRAM              |
  | `WIDE` | 広いメモリ (約 992KB)。テキスト VRAM なし                  |

- 文字モードは `FM11MODE` か `CHCP 932` / `CHCP 437` (`DEVICE=FMNLS.SYS`) で
  切り替える。

## 制限
- 文字色は 16 色、背景色は 1 色。点滅は出ない。
- プリンタ (INT 17h) は無い。
- BIOS を通さずに PC のハードウェアを直接操作するプログラムは動かない。
- BIOS の日付や "IBM" の文字列は無い。

## ライセンス
MS-DOS 4.0 は MIT (Microsoft。`../LICENSE`)。
付属のツールのライセンスは、ディスクの中の各ファイルにある。

## 関連文書
- 使い方: [MANUAL.md](MANUAL.md)
- ビルド: [doc/build.md](doc/build.md)
- 内部の作り: [doc/tec_memo.md](doc/tec_memo.md)
- BIOS シムと共通のコマンド: fm-7-11-misc の `86/fm11bios`
