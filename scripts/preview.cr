# 既定のテーマの見本、部品の見本、配置の見本、設定のページの見本、サイトの OGP の画像、タブのアイコンの枠を PNG へ描き出す。
#
# 実機なしで、色と字の大きさ、2 つの描画先（libcairo、GDI+）の描いた結果を目で確かめるために使う。
# 動かしている OS の描画先で描く。Linux では libcairo、Windows では GDI+ である。
# Linux では手元の libcairo と fontconfig を使うので、日本語の書体（Noto Sans CJK）を入れておく。
# Ubuntu なら libcairo2 と fonts-noto-cjk で入る。
#
# 使い方:
#   crystal run scripts/preview.cr -- [出力先のディレクトリ]
#
# 出力先を省くと tmp/preview に書く。theme.png、widgets.png、widgets-fluent.png、settings-fluent.png、settings-document-fluent.png、settings-column-fluent.png、layout.png、layout-small.png、settings.png、settings-document.png、settings-column.png、icons.png、ogp.png、ogp-en.png、icon.png、icon-test.png ができる。
# 環境変数 PREVIEW_FONT に書体の名前を入れると、その書体で描く。
require "file_utils"
require "../src/ovr_overlaykit_cr"

WIDTH  = 1024
HEIGHT =  640

{% if flag?(:windows) %}
  def preview_canvas(width : Int32, height : Int32) : OvrOverlaykit::GdiplusCanvas
    OvrOverlaykit::GdiplusCanvas.create(width, height) || abort "GDI+ を使えなかった"
  end
{% else %}
  def preview_canvas(width : Int32, height : Int32) : OvrOverlaykit::CairoCanvas
    OvrOverlaykit::CairoCanvas.create(width, height) || abort "libcairo を読み込めなかった"
  end
{% end %}

output = ARGV.first? || File.join("tmp", "preview")
FileUtils.mkdir_p(output)

theme = OvrOverlaykit::Theme.default
roles = theme.roles
type = theme.type
parts = theme.components

canvas = preview_canvas(WIDTH, HEIGHT)
ENV["PREVIEW_FONT"]?.try { |font| canvas.font_family = font }
canvas.clear(roles.background)
canvas.text(parts.margin, 44.0, "ovr_overlaykit_cr", type.title, roles.text, bold: true)
canvas.text(WIDTH - parts.margin, 44.0, OvrOverlaykit::VERSION, type.small, roles.muted, align: OvrOverlaykit::Align::Right)

# 色の役割。枠の上に、色の札と名前を並べる。
swatches = {
  "background" => roles.background, "panel" => roles.panel, "control" => roles.control, "line" => roles.line,
  "text" => roles.text, "muted" => roles.muted, "accent" => roles.accent, "ok" => roles.ok,
  "warn" => roles.warn, "ng" => roles.ng, "danger" => roles.danger,
}
panel_top = 84.0
panel_w = WIDTH - parts.margin * 2
canvas.fill_rect(parts.margin, panel_top, panel_w, 232.0, roles.panel, radius: parts.panel_radius)
canvas.text(parts.margin + 18.0, panel_top + 30.0, "色の役割", type.heading, roles.text, bold: true)
swatches.each_with_index do |(name, color), index|
  column = index % 4
  row = index // 4
  x = parts.margin + 18.0 + column * 240.0
  y = panel_top + 64.0 + row * 54.0
  canvas.fill_rect(x, y, 42.0, 42.0, color, radius: parts.control_radius)
  canvas.stroke_rect(x, y, 42.0, 42.0, roles.line, radius: parts.control_radius, line: 1.0)
  canvas.text(x + 56.0, y + 21.0, name, type.small, roles.text)
end

# 字の役割と、幅へ収める処理。
type_top = panel_top + 232.0 + 16.0
canvas.fill_rect(parts.margin, type_top, panel_w, 284.0, roles.panel, radius: parts.panel_radius)
samples = {
  "title" => type.title, "heading" => type.heading, "body" => type.body, "small" => type.small,
}
samples.each_with_index do |(name, size), index|
  y = type_top + 36.0 + index * 40.0
  canvas.text(parts.margin + 18.0, y, name, type.small, roles.muted)
  canvas.text(parts.margin + 120.0, y, "ダッシュボードの文字 Dashboard 0123", size, roles.text, bold: index < 2)
end

long = "幅に収まらない文字列は、まず字を小さくし、それでも収まらなければ末尾を切る。The quick brown fox jumps over the lazy dog."
fit_top = type_top + 200.0
canvas.text(parts.margin + 18.0, fit_top, "fit", type.small, roles.muted)
OvrOverlaykit::Text.draw_fitted(canvas, parts.margin + 120.0, fit_top, long, type.body, roles.text, 420.0)
canvas.text(parts.margin + 18.0, fit_top + 44.0, "wrap", type.small, roles.muted)
OvrOverlaykit::Text.wrap(canvas, long, type.small, 420.0).first(2).each_with_index do |line, index|
  canvas.text(parts.margin + 120.0, fit_top + 36.0 + index * 22.0, line, type.small, roles.text)
end

abort "theme.png を書けなかった" unless canvas.write_png(File.join(output, "theme.png"))

# 見た目の組。既定の見た目と、別のデザインシステムを当てた見本（Fluent）を、同じ並びで描く。
# 既定のほうは名前に何も付けず、見本のほうは名前の末尾に -fluent を付ける。
default_widgets = OvrOverlaykit::Widgets.new(theme)
designs = {"" => default_widgets, "-fluent" => OvrOverlaykit::Fluent.widgets}

designs.each do |suffix, widgets|
  theme = widgets.theme
  roles = theme.roles
  type = theme.type
  parts = theme.components
  # 部品。左に名前、右に、状態を変えた見本を並べる。

  canvas = preview_canvas(WIDTH, HEIGHT)
  ENV["PREVIEW_FONT"]?.try { |font| canvas.font_family = font }
  canvas.clear(roles.background)
  canvas.text(parts.margin, 44.0, "部品", type.title, roles.text, bold: true)
  widgets.panel(canvas, parts.margin, 84.0, panel_w, HEIGHT - 84.0 - parts.margin)

  height = parts.control_height
  name_x = parts.margin + 18.0
  sample_x = parts.margin + 200.0
  row_y = ->(index : Int32) { 108.0 + index * 62.0 }
  names = %w[button danger_button toggle stepper tab text_box status_dot tone]
  names.each_with_index do |name, index|
    canvas.text(name_x, row_y.call(index) + height / 2, name, type.small, roles.muted)
  end

  y = row_y.call(0)
  widgets.button(canvas, sample_x, y, 170.0, height, "ボタン")
  widgets.button(canvas, sample_x + 186.0, y, 170.0, height, "保存", primary: true)
  widgets.button(canvas, sample_x + 372.0, y, 170.0, height, "押せない", enabled: false)
  widgets.button(canvas, sample_x + 558.0, y, 170.0, height, "幅に収まらない長い文言のボタン")

  y = row_y.call(1)
  widgets.danger_button(canvas, sample_x, y, 170.0, height, "切断")
  widgets.danger_button(canvas, sample_x + 186.0, y, 170.0, height, "もう一度押すと実行", armed: true)
  widgets.danger_button(canvas, sample_x + 372.0, y, 170.0, height, "押せない", enabled: false)

  y = row_y.call(2)
  widgets.toggle(canvas, sample_x, y, 104.0, height, true, "入")
  widgets.toggle(canvas, sample_x + 120.0, y, 104.0, height, false, "切")

  y = row_y.call(3)
  widgets.stepper(canvas, sample_x, y, height, "1500 ms", 56.0, 132.0)
  widgets.stepper(canvas, sample_x + 280.0, y, height, "右のコントローラー", 56.0, 220.0, {"<", ">"})
  widgets.arrow(canvas, sample_x + 628.0, y, 56.0, height, ">", enabled: false)

  y = row_y.call(4)
  %w[全般 長押し 省電力 更新].each_with_index do |label, index|
    widgets.tab(canvas, sample_x + index * 146.0, y, 140.0, height, label, index == 1)
  end

  y = row_y.call(5)
  widgets.text_box(canvas, sample_x, y, 300.0, height, "frame.local")
  widgets.text_box(canvas, sample_x + 316.0, y, 300.0, height, "打てない欄", enabled: false)

  y = row_y.call(6)
  {OvrOverlaykit::Tone::Ok => "働いている", OvrOverlaykit::Tone::Warn => "注意", OvrOverlaykit::Tone::Ng => "止まっている", OvrOverlaykit::Tone::Muted => "未接続"}.each_with_index do |(tone, label), index|
    x = sample_x + index * 186.0
    widgets.status_dot(canvas, x + 6.0, y + height / 2, tone)
    canvas.text(x + 22.0, y + height / 2, label, type.body, roles.text)
  end

  y = row_y.call(7)
  OvrOverlaykit::Tone.values.each_with_index do |tone, index|
    canvas.text(sample_x + index * 124.0, y + height / 2, tone.to_s, type.body, widgets.color(tone))
  end

  name = "widgets#{suffix}.png"
  abort "#{name} を書けなかった" unless canvas.write_png(File.join(output, name))
end

# ここから先は、既定の見た目で描く。
widgets = default_widgets
theme = widgets.theme
roles = theme.roles
type = theme.type
parts = theme.components

# 配置。同じ並びを、大きさの違う 2 つの画面に当てる。設定の行を並べ、最後の行は枠で切り落とす。
{"layout.png" => {WIDTH, HEIGHT}, "layout-small.png" => {720, 420}}.each do |name, (width, height)|
  canvas = preview_canvas(width, height)
  ENV["PREVIEW_FONT"]?.try { |font| canvas.font_family = font }
  canvas.clear(roles.background)

  screen = OvrOverlaykit::Rect.new(0.0, 0.0, width.to_f, height.to_f).inset(parts.margin)
  header, body, footer = OvrOverlaykit::Layout.column(
    screen,
    [OvrOverlaykit::Layout.fixed(widgets.control_height), OvrOverlaykit::Layout.flex, OvrOverlaykit::Layout.fixed(widgets.control_height)],
    gap: 16.0)

  # 上の段。タブは幅を分け合い、右のボタンは文言から幅を決める。
  save_w = widgets.label_width(canvas, "保存", bold: true, padding: 24.0)
  tabs, save = OvrOverlaykit::Layout.row(header, [OvrOverlaykit::Layout.flex, OvrOverlaykit::Layout.fixed(save_w)], gap: 16.0)
  labels = %w[全般 長押し 省電力 更新]
  OvrOverlaykit::Layout.row(tabs, labels.map { OvrOverlaykit::Layout.flex }, gap: 6.0).each_with_index do |cell, index|
    widgets.tab(canvas, *cell.xywh, labels[index], index == 0)
  end
  widgets.button(canvas, *save.xywh, "保存", primary: true)

  # 中の段。行の高さは決め、入り切らない行は枠で切り落とす。
  widgets.panel(canvas, *body.xywh)
  inner = body.inset(18.0, 12.0)
  settings = {"通知を中継する" => "入", "表示する秒数" => "5 秒", "振動の強さ" => "中", "言語" => "日本語", "自動で更新する" => "切", "ログを残す" => "入", "省電力に入るまで" => "10 分"}
  canvas.clip(*inner.xywh) do
    OvrOverlaykit::Layout.rows(inner, settings.size, widgets.control_height, 12.0).each_with_index do |row, index|
      label, value = settings.to_a[index]
      title, control = OvrOverlaykit::Layout.row(row, [OvrOverlaykit::Layout.flex(1.0, 160.0), OvrOverlaykit::Layout.fixed(244.0)], gap: 16.0)
      canvas.text(title.x, title.center_y, label, type.body, roles.text)
      widgets.stepper(canvas, control.x, control.y, control.h, value, 56.0, 132.0)
    end
  end

  # 下の段。左に説明、右に入る行の数。
  note, count = OvrOverlaykit::Layout.row(footer, [OvrOverlaykit::Layout.flex, OvrOverlaykit::Layout.fixed(200.0)])
  fits = Math.min(OvrOverlaykit::Layout.fit(inner.h, widgets.control_height, 12.0), settings.size)
  canvas.text(note.x, note.center_y, "#{width} × #{height}", type.small, roles.muted)
  canvas.text(count.right, count.center_y, "#{fits} / #{settings.size} 行が入る", type.small, roles.muted, align: OvrOverlaykit::Align::Right)

  abort "#{name} を書けなかった" unless canvas.write_png(File.join(output, name))
end

designs.each do |suffix, widgets|
  theme = widgets.theme
  roles = theme.roles
  type = theme.type
  parts = theme.components
  # 設定のページ。行の種類をひととおり並べた枚と、中で送れる欄を途中まで送った枚を描く。
  page = OvrOverlaykit::SettingsPage.new(widgets, theme, toggle_label: ->(on : Bool) { on ? "入" : "切" })
  general = [
    OvrOverlaykit::Setting.new("", "通知", OvrOverlaykit::SettingKind::Heading),
    OvrOverlaykit::Setting.new("relay", "通知を中継する", OvrOverlaykit::SettingKind::Toggle, on: true),
    OvrOverlaykit::Setting.new("seconds", "表示する秒数", OvrOverlaykit::SettingKind::Stepper, value: "5", edit: "5"),
    OvrOverlaykit::Setting.new("language", "言語", OvrOverlaykit::SettingKind::Choice, value: "日本語"),
    OvrOverlaykit::Setting.new("title", "件名の書式", OvrOverlaykit::SettingKind::Text, value: "{app}: {title}", edit: "{app}: {title}"),
    OvrOverlaykit::Setting.new("icon", "アイコンを上書きする", OvrOverlaykit::SettingKind::Optional, value: "bell", on: true, edit: "bell"),
    OvrOverlaykit::Setting.new("", "説明の文は、押せない行として出る。長ければ折り返す。", OvrOverlaykit::SettingKind::Note),
    OvrOverlaykit::Setting.new("test", "テスト通知を送る", OvrOverlaykit::SettingKind::Button, on: true),
    OvrOverlaykit::Setting.new("more", "枚に入り切らない行は次の枚へ送る", OvrOverlaykit::SettingKind::Toggle),
  ]
  license = Array.new(48) { |index| "#{index + 1} 行目。中で送れる欄は、枚の残りの高さを使い、行の単位で送る。" }.join("\n")
  tabs = [
    OvrOverlaykit::SettingsTab.new("general", "全般", general),
    OvrOverlaykit::SettingsTab.new("about", "このアプリについて", [
      OvrOverlaykit::Setting.new("", "権利表記", OvrOverlaykit::SettingKind::Heading),
      OvrOverlaykit::Setting.new("", license, OvrOverlaykit::SettingKind::Document),
    ]),
  ]
  bar = OvrOverlaykit::SettingsBar.new("保存していない変更がある", true, [
    OvrOverlaykit::Setting.new("save", "保存", OvrOverlaykit::SettingKind::Button, value: "primary", on: true),
  ])
  {"settings#{suffix}.png" => {"general", 0}, "settings-document#{suffix}.png" => {"about", 12}}.each do |name, (tab, inner)|
    canvas = preview_canvas(WIDTH, HEIGHT)
    ENV["PREVIEW_FONT"]?.try { |font| canvas.font_family = font }
    canvas.clear(roles.background)
    canvas.text(parts.margin, 44.0, "設定", type.title, roles.text, bold: true)
    page.render(canvas, [] of OvrOverlaykit::Hit, tabs, bar, tab: tab, inner: inner)
    abort "#{name} を書けなかった" unless canvas.write_png(File.join(output, name))
  end

  # 片側の列に置く設定。左の列と、行の下の枠はアプリが描くものなので、見本では枠だけを置く。
  column = OvrOverlaykit::SettingsColumn.new(widgets, theme, toggle_label: ->(on : Bool) { on ? "入" : "切" })
  column_tabs = [
    OvrOverlaykit::SettingsTab.new("general", "全般", [
      OvrOverlaykit::Setting.new("", "通知", OvrOverlaykit::SettingKind::Heading),
      OvrOverlaykit::Setting.new("relay", "通知を中継する", OvrOverlaykit::SettingKind::Toggle, on: true),
      OvrOverlaykit::Setting.new("seconds", "表示する秒数", OvrOverlaykit::SettingKind::Stepper, value: "5 秒"),
      OvrOverlaykit::Setting.new("language", "言語", OvrOverlaykit::SettingKind::Choice, value: "日本語"),
      OvrOverlaykit::Setting.new("sound", "長い項目名は、右の部品に重ならない幅へ字を小さくして収める", OvrOverlaykit::SettingKind::Toggle),
    ]),
    OvrOverlaykit::SettingsTab.new("power", "省電力", [] of OvrOverlaykit::Setting),
    OvrOverlaykit::SettingsTab.new("update", "更新", [] of OvrOverlaykit::Setting),
  ]
  begin
    canvas = preview_canvas(WIDTH, HEIGHT)
    ENV["PREVIEW_FONT"]?.try { |font| canvas.font_family = font }
    canvas.clear(roles.background)
    canvas.text(parts.margin, 44.0, "片側の列に置く設定", type.title, roles.text, bold: true)
    area = column.style.area
    side = OvrOverlaykit::Rect.new(parts.margin, area.y, area.x - parts.margin * 2, area.h)
    widgets.panel(canvas, *side.xywh)
    canvas.text(side.x + 20.0, side.y + 30.0, "アプリが描く列", type.heading, roles.muted, bold: true)
    bottom = column.render(canvas, [] of OvrOverlaykit::Hit, column_tabs, "general")
    below = OvrOverlaykit::Rect.new(area.x, bottom + 12.0, area.w, area.bottom - bottom - 12.0)
    widgets.panel(canvas, *below.xywh)
    canvas.text(below.x + 20.0, below.y + 30.0, "行の下は、アプリが描く枠", type.heading, roles.muted, bold: true)
    widgets.danger_button(canvas, below.x + 20.0, below.y + 60.0, below.w - 40.0, 52.0, "もう一度押すと終了する", armed: true, armed_size: type.body)
    name = "settings-column#{suffix}.png"
    abort "#{name} を書けなかった" unless canvas.write_png(File.join(output, name))
  end
end

# ここから先も、既定の見た目で描く。
widgets = default_widgets
theme = widgets.theme
roles = theme.roles
type = theme.type
parts = theme.components

# 取り込んだアイコン。線と塗りを上下に並べ、下の段には大きさを変えたものと、部品に載せたものを置く。
begin
  canvas = preview_canvas(WIDTH, HEIGHT)
  ENV["PREVIEW_FONT"]?.try { |font| canvas.font_family = font }
  canvas.clear(roles.background)
  canvas.text(parts.margin, 44.0, "アイコン", type.title, roles.text, bold: true)
  names = OvrOverlaykit::FluentIcons::ALL.keys.select(&.ends_with?("_regular")).map(&.rchop("_regular"))
  columns = 10
  cell = (WIDTH - parts.margin * 2) / columns
  names.each_with_index do |name, index|
    x = parts.margin + (index % columns) * cell
    y = 80.0 + (index // columns) * 150.0
    widgets.panel(canvas, x + 4.0, y, cell - 8.0, 138.0)
    OvrOverlaykit::FluentIcons::ALL["#{name}_regular"].draw_centered(canvas, x + cell / 2, y + 34.0, 36.0, roles.text)
    OvrOverlaykit::FluentIcons::ALL["#{name}_filled"].draw_centered(canvas, x + cell / 2, y + 84.0, 36.0, roles.accent)
    label, size = OvrOverlaykit::Text.fit(canvas, name, type.small, cell - 16.0)
    canvas.text(x + cell / 2, y + 120.0, label, size, roles.muted, align: OvrOverlaykit::Align::Center)
  end
  bottom = 80.0 + ((names.size - 1) // columns + 1) * 150.0 + 20.0
  x = parts.margin + 8.0
  [16.0, 24.0, 32.0, 48.0, 72.0, 96.0].each do |size|
    OvrOverlaykit::FluentIcons::ALERT_FILLED.draw(canvas, x, bottom + 96.0 - size, size, roles.text)
    x += size + 20.0
  end
  x += 20.0
  {OvrOverlaykit::FluentIcons::CHEVRON_LEFT_FILLED, OvrOverlaykit::FluentIcons::CHEVRON_RIGHT_FILLED,
   OvrOverlaykit::FluentIcons::SUBTRACT_FILLED, OvrOverlaykit::FluentIcons::ADD_FILLED}.each do |icon|
    widgets.arrow(canvas, x, bottom + 48.0, 56.0, 46.0, "")
    icon.draw_centered(canvas, x + 28.0, bottom + 71.0, 24.0, roles.accent)
    x += 68.0
  end
  abort "icons.png を書けなかった" unless canvas.write_png(File.join(output, "icons.png"))
end

# サイトを SNS やチャットに貼ったときに出る画像（OGP）。日本語のページ用と、英語のページ用を描く。
# 貼った先では幅 500 ほどに縮むので、見出しを大きく取り、下に部品を 1 枚の枠で並べる。
# 大きさは、貼った先の多くが前提にしている 1200x630 である。
OGP_WIDTH  = 1200
OGP_HEIGHT =  630

ogp_cards = {
  "ogp.png" => {
    lines: {"SteamVR ダッシュボードのための", "Crystal 製 UI キット"},
    lead:  "ブラウザエンジンも GUI ツールキットも要りません",
    tabs:  %w[全般 長押し 省電力 更新],
    rows:  {"通知を中継する", "入", "表示する秒数", "5 秒"},
    state: {"働いている", "ボタン", "もう一度押すと実行", "保存"},
  },
  "ogp-en.png" => {
    lines: {"A Crystal UI kit", "for the SteamVR dashboard"},
    lead:  "No browser engine, no GUI toolkit",
    tabs:  ["General", "Long press", "Power", "Update"],
    rows:  {"Relay notifications", "On", "Seconds to show", "5 s"},
    state: {"Running", "Button", "Press again to run", "Save"},
  },
}
ogp_cards.each do |name, card|
  canvas = preview_canvas(OGP_WIDTH, OGP_HEIGHT)
  ENV["PREVIEW_FONT"]?.try { |font| canvas.font_family = font }
  canvas.clear(roles.background)
  edge = 64.0
  inner = OGP_WIDTH - edge * 2

  canvas.text(edge, 78.0, "ovr_overlaykit_cr", 32.0, roles.accent, bold: true)
  card[:lines].each_with_index do |line, index|
    OvrOverlaykit::Text.draw_fitted(canvas, edge, 160.0 + index * 82.0, line, 64.0, roles.text, inner, bold: true)
  end
  OvrOverlaykit::Text.draw_fitted(canvas, edge, 316.0, card[:lead], 30.0, roles.muted, inner)

  # 部品の枠。上からタブ、設定の行、ボタンの行。
  height = 46.0
  top = 366.0
  widgets.panel(canvas, edge, top, inner, 210.0)
  left = edge + 24.0
  right = edge + inner - 24.0

  y = top + 20.0
  card[:tabs].each_with_index do |label, index|
    widgets.tab(canvas, left + index * 176.0, y, 168.0, height, label, index == 0)
  end
  widgets.button(canvas, right - 168.0, y, 168.0, height, card[:state][3], primary: true)

  y += height + 16.0
  half = (right - left) / 2
  canvas.text(left, y + height / 2, card[:rows][0], type.body, roles.text)
  widgets.toggle(canvas, left + half - 24.0 - 104.0, y, 104.0, height, true, card[:rows][1])
  canvas.text(left + half + 24.0, y + height / 2, card[:rows][2], type.body, roles.text)
  widgets.stepper(canvas, right - 232.0, y, height, card[:rows][3], 56.0, 120.0)

  y += height + 16.0
  widgets.status_dot(canvas, left + 6.0, y + height / 2, OvrOverlaykit::Tone::Ok)
  canvas.text(left + 22.0, y + height / 2, card[:state][0], type.body, roles.text)
  widgets.button(canvas, left + half - 24.0 - 200.0, y, 200.0, height, card[:state][1])
  widgets.danger_button(canvas, left + half + 24.0, y, 244.0, height, card[:state][2], armed: true)
  widgets.text_box(canvas, right - 232.0, y, 232.0, height, "frame.local")

  abort "#{name} を書けなかった" unless canvas.write_png(File.join(output, name))
end

# タブのアイコンの枠。印は、見本として丸を 1 つ描く。
{"icon.png" => false, "icon-test.png" => true}.each do |name, inverted|
  icon = preview_canvas(OvrOverlaykit::IconFrame::SIZE, OvrOverlaykit::IconFrame::SIZE)
  OvrOverlaykit::IconFrame.render(icon, theme, inverted) do |glyph, size, stroke|
    icon.arc(size / 2, size / 2, size * 0.24, 0.0, Math::PI * 2, glyph, stroke)
  end
  abort "#{name} を書けなかった" unless icon.write_png(File.join(output, name))
end

violations = theme.violations
abort "既定のテーマが下限を下回っている:\n#{violations.join("\n")}" unless violations.empty?
puts "#{output} に書き出した"
