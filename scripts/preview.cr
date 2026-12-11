# 既定のテーマの見本、部品の見本、タブのアイコンの枠を PNG へ描き出す。
#
# 実機なしで、色と字の大きさ、2 つの描画先（libcairo、GDI+）の描いた結果を目で確かめるために使う。
# 動かしている OS の描画先で描く。Linux では libcairo、Windows では GDI+ である。
# Linux では手元の libcairo と fontconfig を使うので、日本語の書体（Noto Sans CJK）を入れておく。
# Ubuntu なら libcairo2 と fonts-noto-cjk で入る。
#
# 使い方:
#   crystal run scripts/preview.cr -- [出力先のディレクトリ]
#
# 出力先を省くと tmp/preview に書く。theme.png、widgets.png、icon.png、icon-test.png ができる。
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

# 部品。左に名前、右に、状態を変えた見本を並べる。
widgets = OvrOverlaykit::Widgets.new(theme)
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

abort "widgets.png を書けなかった" unless canvas.write_png(File.join(output, "widgets.png"))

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
