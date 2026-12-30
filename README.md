<img src="https://raw.githubusercontent.com/limit7412/ovr_overlaykit_cr/master/site/assets/logo.svg" alt="ovr_overlaykit_cr のロゴ" width="96" height="96">

# ovr_overlaykit_cr

[English](https://github.com/limit7412/ovr_overlaykit_cr/blob/master/README.en.md) ・ [サイト](https://limit7412.github.io/ovr_overlaykit_cr/)

SteamVR のダッシュボードにタブを出すアプリのための、Crystal 向けの画面の部品集である。

画面は CPU で描いた RGBA の画素を IVROverlay へ渡して出す。ブラウザエンジンも GUI ツールキットも使わない。
OpenVR と libcairo は実行時に読むので、使う側の実行ファイルに動的な依存は増えない。

[KxFrameControllerManager](https://github.com/limit7412/KxFrameControllerManager) と
[KxNotifyUtils](https://github.com/limit7412/KxNotifyUtils) のダッシュボードが別々に持っていた同じコードを、1 つにまとめるために作った。

## 状態

作り始めたばかりで、版は 0.1 の系列である。型とメソッドの名前は、断りなく変わる。

下の層（描画先、SteamVR へ出す手段、入力の読み取り、見た目の値）、部品の描き方、タブの寿命の管理、配置がある。
設定画面は、全面を使う形（タブ、枚送り、下の帯の保存ボタン）と、画面の片側の列に置く形がある。
使い方の案内、見本の画像、API の一覧は [サイト](https://limit7412.github.io/ovr_overlaykit_cr/) にある。
全体の方針と進める順番は [KxNotifyUtils の issue 131](https://github.com/limit7412/KxNotifyUtils/issues/131) にある。

## 入っているもの

| 型 | 役割 | 動く OS |
|---|---|---|
| `Canvas`、`Color`、`Align` | 描画先の抽象。塗り、枠、線、円弧、文字を描く。四角で切り抜ける。 | どちらも |
| `CairoCanvas` | libcairo を実行時に dlopen して描く `Canvas`。 | Linux |
| `GdiplusCanvas` | GDI+ で描く `Canvas`。画素を倍率で増やして描ける。 | Windows |
| `RecordingCanvas` | 描いた内容を記録するだけの `Canvas`。画面のコードの spec に使う。 | どちらも |
| `OverlayRepository` | タブを SteamVR へ出す手段の抽象。 | どちらも |
| `OpenVROverlay` | libopenvr_api.so を dlopen し、自分で OpenVR を初期化する実装。 | Linux |
| `SharedOpenVROverlay` | アプリがすでに初期化した OpenVR の接続を借りる実装。 | どちらも |
| `OverlayPointer`、`Input` | レーザーの動き、スクロール、キーボード、「閉じる」、タブが見えたことの読み取りと、コントローラーを震わせる返し。 | どちらも |
| `DashboardTab` | タブの寿命の管理。SteamVR へのつなぎ直し、終了のときの片付け、バーに載らなかったタブの作り直し。 | どちらも |
| `TextureUploader`、`D3D11Texture` | 画面をテクスチャで渡す手段。渡し直してもタブが消えない。 | Windows |
| `Hit`、`Action` | 押せる場所と、押されたときに行うことの綴り。 | どちらも |
| `Rect`、`Layout` | 四角を行、列、格子に分ける配置。決まった大きさ（fixed）と、残りを分け合う大きさ（flex）を並べて指定する。 | どちらも |
| `Theme` | 色、字の大きさ、余白、部品の形。基本の値、役割、部品の 3 段で持つ。 | どちらも |
| `Text` | 文字列を幅へ収める処理と、折り返し。 | どちらも |
| `Widgets`、`Tone` | 部品の描き方（ボタン、入と切、値を動かすボタン、タブ、枠）と、良し悪しの色分け。継いで形を差し替えられる。 | どちらも |
| `Setting`、`SettingsTab`、`SettingsBar` | 設定画面の行、タブ、下の帯の宣言。 | どちらも |
| `SettingsPage` | 全面を使う設定のページ。タブを並べ、行を枚に分け、下の帯にボタンを置く。寸法は `Style` で渡す。 | どちらも |
| `SettingsForm` | 設定画面の値の入れ物と、行を作る小道具。下書きにして保存する流れと、押すたびに保存する流れを、継いだクラスが選ぶ。 | どちらも |
| `SettingsColumn` | 画面の片側の列に置く設定。同じ幅のタブと、入と切、数値、候補の行を並べる。行の下端を返すので、その下の枠はアプリが描く。寸法は `Style` で渡す。 | どちらも |
| `Confirm` | 2 回押しの確認。取り消せない操作を、同じ場所を期限のうちに 2 回押したときだけ通す。 | どちらも |
| `LongPress` | 長押し。押したまま時間が過ぎたら通し、レーザーが動くか外へ出たら取り消す。進み具合も返す。 | どちらも |
| `Scroller`、`Scrollable` | 中で送れる欄を、送るボタン、掴んで送る操作、惰性、スティックで送る。 | どちらも |
| `IconFrame` | タブのアイコンの枠。中の印はアプリが描く。 | どちらも |
| `Outline` | 塗る形の輪郭（直線と曲線）。SVG の path 要素の d 属性を読める。`Canvas#fill_outline` で塗る。 | どちらも |
| `Icon`、`FluentIcons` | 1 色で塗るアイコンと、Fluent UI System Icons から取り込んだもの。足すときは `scripts/import_fluent_icons.cr` を使う。 | どちらも |
| `Fluent` | 既定とは別のデザインシステムを当てる見本。Fluent 2 の暗い配色に寄せたテーマ（`Fluent.theme`）と部品（`Fluent.widgets`）。 | どちらも |

## 使い方

`shard.yml` に足し、`shard.lock` をリポジトリに入れて版を固定する。

```yaml
dependencies:
  ovr_overlaykit_cr:
    github: limit7412/ovr_overlaykit_cr
    version: ~> 0.1.0
```

0.x の間は、互換を壊す変更で 2 桁目が上がる。`~> 0.1.0` と書いておけば、`shards update` で入るのは 0.1 の中の版だけになる。

Linux でタブを 1 つ出し、ボタンを押した回数を数える例が [examples/minimal.cr](https://github.com/limit7412/ovr_overlaykit_cr/blob/master/examples/minimal.cr) にある。流れは次のとおりである。

```crystal
require "ovr_overlaykit_cr"

theme = OvrOverlaykit::Theme.default
overlay = OvrOverlaykit::OpenVROverlay.new
canvas = OvrOverlaykit::CairoCanvas.create(1024, 640)
abort "libcairo を読み込めなかった" unless canvas
abort "SteamVR が動いていない" unless overlay.open

handle = overlay.create_dashboard("example.dashboard", "Example", 2.4_f32)
abort "タブを作れなかった" unless handle
overlay.enable_pointer(handle, canvas.width, canvas.height)

# 描くのと同時に、押せる場所を覚えておく。
canvas.clear(theme.roles.background)
canvas.fill_rect(24.0, 96.0, 240.0, 64.0, theme.roles.control, radius: theme.components.control_radius)
canvas.text(144.0, 128.0, "押す", theme.type.body, theme.roles.text, align: OvrOverlaykit::Align::Center)
hits = [OvrOverlaykit::Hit.new(24.0, 96.0, 240.0, 64.0, "press")]
overlay.set_raw(handle, canvas.rgba, canvas.pixel_width, canvas.pixel_height)

until overlay.quit_requested?
  overlay.input(handle, canvas.height).clicks.each do |click|
    hit = OvrOverlaykit::Hit.find(hits, click.x, click.y)
    puts hit.action if hit
  end
  sleep 50.milliseconds
end
```

アプリがボタン入力などのために OpenVR をすでに初期化しているなら、`OpenVROverlay` の代わりに `SharedOpenVROverlay` を使う。
OpenVR の初期化はプロセスに 1 つしか持てないためである。接続の持ち主から、IVROverlay の FnTable を返す Proc を渡す。

### 画面の渡し方

画素をそのまま渡す方法（`SetOverlayRaw`）は、渡すたびにタブが一瞬消える。
そのため、描き直すのは内容が変わったときだけにする。
Windows では `D3D11Texture` を `SharedOpenVROverlay` へ渡すと、同じテクスチャを書き換えて渡すので、タブは消えない。

### 見た目を変える

色と寸法は `Theme` が持つ。既定の値は、2 つのアプリが使ってきた暗い配色である。
変えるときは、役割へ割り当てる色を差し替える。

```crystal
roles = OvrOverlaykit::Theme::Roles.new(accent: OvrOverlaykit::Color.hex(0xff8a3d))
theme = OvrOverlaykit::Theme.default.copy_with(roles: roles)
theme.violations # => 空なら、VR で守る寸法の下限を守れている
```

ダッシュボードはレーザーで押し、画面は数メートル先に浮かぶ。
字の最小の大きさ、押せる部品の最小の高さ、字と地の明るさの比には下限を置いてあり、`Theme#violations` が下回った点を返す。

部品は `Widgets` が描く。位置と大きさは呼ぶ側が決め、押せる場所（`Hit`）も呼ぶ側が作る。

```crystal
widgets = OvrOverlaykit::Widgets.new(theme)
widgets.button(canvas, 24.0, 96.0, 240.0, 42.0, "保存", primary: true)
widgets.toggle(canvas, 24.0, 150.0, 104.0, 42.0, true, "入")
hits << OvrOverlaykit::Hit.new(24.0, 96.0, 240.0, 42.0, "save")
```

部品の形を変えるときは、`Widgets` を継いで、そのメソッドだけを書き換える。

### 別のデザインシステムを当てる

既定とは別のデザインシステムを当てるときは、`Widgets` を丸ごと取り替える。
見本として、Fluent 2 の暗い配色に寄せた `Fluent` を同梱している。既定の見た目は変わらない。

```crystal
widgets = OvrOverlaykit::Fluent.widgets
canvas.clear(widgets.theme.roles.background)
widgets.button(canvas, 24.0, 96.0, 240.0, 42.0, "保存", primary: true)
page = OvrOverlaykit::SettingsPage.new(widgets) # 画面が描く字と線も、部品のテーマに揃う
```

自分のデザインシステムは、値（色、角の丸み、縁の太さ、余白）を入れた `Theme` と、形の違う部品だけを書き換えた `Widgets` の子クラスで作る。
手順は[使い方の案内](https://limit7412.github.io/ovr_overlaykit_cr/guide.html#design)にある。

## 動かすのに要るもの

- Crystal 1.19 以上。CI は 1.22.3 で回している。
- Linux: SteamVR（`libopenvr_api.so`）、libcairo、日本語を描くなら Noto Sans CJK。どれも Steam Frame の SteamOS に入っている。
- Windows: SteamVR。GDI+ と Direct3D 11 は Windows が持っている。

## 開発

```sh
crystal tool format --check src spec scripts examples
crystal spec
crystal run scripts/preview.cr -- tmp/preview
```

`scripts/preview.cr` は、既定のテーマの見本、部品の見本、配置の見本、設定のページの見本、アイコンの枠を PNG へ描き出す。
CI は Linux（libcairo）と Windows（GDI+）の両方で描き、成果物に残す。
`GdiplusCanvas` と `D3D11Texture` の spec は Windows でだけ動く。

### サイト

```sh
./scripts/build_site.sh _site
```

`site/` のページ、見本の画像、`crystal docs` の API の一覧を `_site` へ組み立てる。
ページに載せるコードは、組み立てるときに `examples/` から写す。CI が型検査しているファイルなので、載っているコードは動く。
master に入ると、`.github/workflows/pages.yml` が組み立て直して GitHub Pages へ出す。

### 版とリリース

版の正は `shard.yml` の `version` である。`OvrOverlaykit::VERSION` も、コンパイルのときにそこから読む。

使う側から見える変更を入れる PR で `version` を上げる。その PR が master に入ると、`.github/workflows/release.yml` が `v<version>` のタグとリリースを作る。タグは手で打たない。同じ版のタグがすでにあれば、何も起きない。

タグに `v` を付けるのは、shards が版として読むのが `v` で始まるタグだけだからである。
プレリリースの版は作らない。マージ前の変更をアプリで試すときは、アプリの `shard.yml` で `branch:` か `commit:` を指し、確かめ終えたら `version:` へ戻す。

## ライセンス

[MIT License](https://github.com/limit7412/ovr_overlaykit_cr/blob/master/LICENSE)。写したコードの出どころは [THIRD-PARTY-NOTICES.md](https://github.com/limit7412/ovr_overlaykit_cr/blob/master/THIRD-PARTY-NOTICES.md) にある。
