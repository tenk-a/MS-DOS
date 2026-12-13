# MS-DOS for FM-11

このフォークは MS-DOS v4.0 の富士通 FM-11 EX/BS への移植版です。  
AI (Claude code, Codex) を用いて作業しています。

DISK 等 BIOS は可能な範囲で IBM-PC(XT) に似せています。

DOS/V APIでコンソール画面対応が可能で、
また、768KB以上メモリをつんでいれば 0xB8000 の TEXT-VRAM を
簡易なシミュレート対応できます。  
あくまで FM-11のフォント＆テキスト属性で出来る範囲、ですが。

運がよければ IBM-PC 用のソフトが動く可能性があり、 VZ Editor は動きました:)

FM-11 はよくもわるくも8088側メモリマップに I/O が少ないため、
PC/XT TEXT-VRAM シミュを行わなければ、
900KB 前後のメモリが使える MS-DOS 機になります。

エミュレータは nanno-net MIYAZAKI氏の FM11.exe で動作確認しています。

## 実機転送

実機に関しては、5インチ 2HD 版のみ確認。  

FM-11 でブート可能な 5インチ 2HD は、シリンダ 0 が単密 128バイト x 26 セクタ、
が必須という特殊なモノであるため、[dskimg_w](https://github.com/tenk-a/fm-7-11-misc/blob/main/tools/dskimg/README.md) というツールを作って、
PC-98 の MS-DOS にて 5インチドライブで書き込んで試しました。

```
dskimg_w --format md11xtdv.d77 b:
```

他に FM-11 用と PCAT 用がありますが、PCAT は実機が無く全くの未確認です。

## DriveWire

DriveWire という仕組みで、ホストコンピュータとシリアル(RS-232C)接続し、
ホストのdiskイメージを外部ストレージとして使うことが出来ます。

FM-11 は 19200 bps でフロッピーよりもおそいですが、
30MB ほどの HDD 的 DISKイメージにアクセス可能です。  
詳しくは [fm-7-11-misc/doc/drivewire.md](https://github.com/tenk-a/fm-7-11-misc/blob/main/doc/drivewire.md) を参照のこと。

## 動かない元プログラム

MS-DOS 4.0 に元からあるプログラムのうち、FM-11 で動かないもの。

| プログラム                         | 理由                            | FM-11 用   |
|------------------------------------|---------------------------------|------------|
| FORMAT.COM                         | BIOS でのフォーマットができない | FORMAT.EXE |
| SYS.COM                            | FM-11 の起動部を書けない        | SYS.EXE    |
| FDISK、FASTOPEN、SMARTDRV.SYS      | PC 固定ディスク用               | -          |
| KEYB、KEYBOARD.SYS                 | PC のキーボード用               | -          |
| ANSI.SYS                           | PC XT/AT 用 I/O 使用            | FMANSI.SYS |
| DISPLAY.SYS                        | EGA、LCD 用                     | FMNLS.SYS  |
| GRAFTABL、GRAPHICS                 | CGA、IBM 系プリンタ用           | -          |
| PRINTER.SYS                        | IBM 系プリンタ用                | -          |
| XMA2EMS.SYS、XMAEM.SYS、EMM386.SYS | 専用の拡張メモリカード、386 用  | 内蔵の EMS |
| IFSFUNC、FILESYS                   | 対応する IFS ドライバがない     | -          |
| SELECT                             | IBM PC への導入用               | -          |

| 一部動作しないプログラム           | 動かないところ                  |            |
|------------------------------------|---------------------------------|------------|
| MODE                               | プリンタの設定、COM1 の速度など |            |
| PRINT                              | プリンタへの印刷                |            |
| RAMDRIVE.SYS、VDISK.SYS            | `/E` (AT の拡張メモリ)          |            |

- BACKUP、DISKCOPY、DISKCOMP は FM-11 用に修正済。

-----------------------------------------------------------------------------------------
<img width="150" height="150" align="left" style="float: left; margin: 0 10px 0 0;" alt="MS-DOS logo" src=".readmes/msdos-logo.png">   

# MS-DOS v1.2 及び v2.0 のソースコード
このリポジトリは、MS-DOS v1.25 及び MS-DOS v2.0 のオリジナルのソースコード及びコンパイルされたバイナリを含んでいます。

これらは、[元々、コンピューター歴史博物館に2014年3月25日に公開されたもの]( http://www.computerhistory.org/atchm/microsoft-ms-dos-early-source-code/)と同じであり、見つけやすいよう、外部の書物や作品に参照されやすいよう、そして初期のOSに興味を持つ人々に調査や実験を許可するよう、こちらのリポジトリに（再）公開されました。

# ライセンス
このリポジトリのすべてのファイルは、このリポジトリの最上層にある[LICENSE file](https://github.com/Microsoft/MS-DOS/blob/master/LICENSE.md) にあるように [MIT (OSI) ライセンス]( https://en.wikipedia.org/wiki/MIT_License)のもとリリースされています。

# コントリビュート!
このリポジトリのソースコードは歴史的な参考文献であり、変更されるものではありませんので、ソースコードを変更するようなプルリクエストは**送らないで下さい**。しかし、このリポジトリをforkして実験することは構いません😊

しかしながら、もしソースコードではないコンテンツ（例：このREADMEのような）の追加やファイルの変更を送信して下さるなら、PRを介して送信して頂ければ我々はレビューし、熟考します。

このプロジェクトは [Microsoft Open Source Code of Conduct](https://opensource.microsoft.com/codeofconduct/)に適合しています。詳しくは、[Code of Conduct FAQ](https://opensource.microsoft.com/codeofconduct/faq/)を見るか、追加の質問やコメントは[opencode@microsoft.com](mailto:opencode@microsoft.com)にお送り下さい。
