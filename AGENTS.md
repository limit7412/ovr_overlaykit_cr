# AGENTS

## review

Always review in Japanese.

## document / comment

コメントやドキュメンテーションなど日本語の文章を書くときは下記を読む
  - .claude/skills/japanese-tech-writing
  - .claude/skills/cognitive-rhythm-writing

## github

- 機能実装時はデフォルトブランチへのPRを作成する
- ある程度の単位でcommit、pushしPRとissueが存在すれば更新する
- PRに付いた指摘が無いか都度確認してあれば必要な対応か検討して、必要なら修正する
  - 付いた指摘に対してはcommit idをつけて返答をしてresolveする
- PRのスコープ外の問題が発覚した場合は別途issueを作成する
- issueの解決を目的とした場合は修正中都度issueの本文を更新し必要に応じてコメントをつける

## version

- 版の正は shard.yml の version である。タグは手で打たない。master に入ると `.github/workflows/release.yml` が `v<version>` を作る
- 使う側から見える変更（型やメソッドの追加と変更、動きの変更）を入れる PR では、shard.yml の version を上げる
- 0.x の間は、互換を壊す変更で 2 桁目を、それ以外で 3 桁目を上げる
- 文書、CI、spec だけの PR では上げない

## library

- 公開する前提のライブラリである。秘密の値、利用者の環境に固有のパス、アプリ固有の名前を入れない
- 全体の方針と進める順番は limit7412/KxNotifyUtils の issue 131 にある
- GPL のコードは写さない。MIT と Apache-2.0 のものを取り込むときは THIRD-PARTY-NOTICES.md に載せる
- Canvas に足す機能は cairo と GDI+ の両方に実装する
- 動的な依存を増やさない。libcairo と OpenVR は実行時に読む
