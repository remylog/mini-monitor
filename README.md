# Mini Monitor

macOS の「アクティビティモニタ」の簡易版。CPU・メモリ・スワップ・GPU・ネットワーク・ストレージを、
Apple らしいグラフィカルなデザインで確認できます。SwiftUI + Swift Charts 製。

## 機能
- メモリ使用量の大きいアプリ Top 5(同じアプリのヘルパープロセスは合算)
- CPU: 全体・ユーザー・システム、履歴グラフ、コアごとの使用率
- メモリ: 内訳(アプリ / 確保済み / 圧縮 / キャッシュ / 空き)、メモリプレッシャー、スワップ
- GPU: 使用率の履歴
- ネットワーク: 受信・送信速度
- ストレージ: 使用率と空き容量
- 縦長ウィンドウ。幅を広げると 2 列レイアウトに切り替わります

## 動作環境
- macOS 14 以降
- ビルドには Xcode(Swift 5.9 以降)が必要

## ダウンロード
[Releases](../../releases) から `MiniMonitor-*-macOS.zip` をダウンロードして展開し、`Mini Monitor.app` を `/Applications` に移動してください(Apple Silicon / Intel 両対応)。

> 署名・公証していないアプリのため、初回は Finder で右クリック →「開く」で起動してください。
> 「壊れている」と表示される場合は、ターミナルで次を実行します。
> ```bash
> xattr -dr com.apple.quarantine "/Applications/Mini Monitor.app"
> ```

## ビルドと実行
```bash
./build.sh            # UNIVERSAL=1 ./build.sh で Intel 両対応
open "build/Mini Monitor.app"
```

## アイコンの再生成
```bash
swiftc -O tools/make_icon.swift -o /tmp/make_icon
/tmp/make_icon /tmp/AppIcon.iconset
iconutil -c icns /tmp/AppIcon.iconset -o Resources/AppIcon.icns
```

## ライセンス
MIT
