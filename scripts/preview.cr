# 既定のテーマの見本と、タブのアイコンの枠を PNG へ描き出す。
#
# 実機なしで、色と字の大きさ、2 つの描画先（libcairo、GDI+）の描いた結果を目で確かめるために使う。
# 動かしている OS の描画先で描く。Linux では libcairo、Windows では GDI+ である。
# Linux では手元の libcairo と fontconfig を使うので、日本語の書体（Noto Sans CJK）を入れておく。
# Ubuntu なら libcairo2 と fonts-noto-cjk で入る。
#
# 使い方:
#   crystal run scripts/preview.cr -- [出力先のディレクトリ]
#
# 出力先を省くと tmp/preview に書く。theme.png、icon.png、icon-test.png ができる。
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

# 押せる部品の形。
button_x = 600.0
canvas.fill_rect(button_x, fit_top - 21.0, 180.0, parts.control_height, roles.control, radius: parts.control_radius)
canvas.stroke_rect(button_x, fit_top - 21.0, 180.0, parts.control_height, roles.accent, radius: parts.control_radius, line: parts.control_border)
canvas.text(button_x + 90.0, fit_top, "ボタン", type.body, roles.text, align: OvrOverlaykit::Align::Center)
canvas.fill_rect(button_x + 196.0, fit_top - 21.0, 180.0, parts.control_height, roles.accent, radius: parts.tab_radius)
canvas.text(button_x + 286.0, fit_top, "選んだタブ", type.small, roles.background, bold: true, align: OvrOverlaykit::Align::Center)

abort "theme.png を書けなかった" unless canvas.write_png(File.join(output, "theme.png"))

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
