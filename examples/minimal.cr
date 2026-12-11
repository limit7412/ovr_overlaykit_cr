# ダッシュボードにタブを 1 つ出し、ボタンを押した回数を数える。Linux で動かす。
#
#   crystal run examples/minimal.cr
#
# SteamVR が動いていなければ、何もせずに終わる。
require "../src/ovr_overlaykit_cr"

WIDTH  = 1024
HEIGHT =  640

theme = OvrOverlaykit::Theme.default
overlay = OvrOverlaykit::OpenVROverlay.new
canvas = OvrOverlaykit::CairoCanvas.create(WIDTH, HEIGHT)
abort "libcairo を読み込めなかった" unless canvas
abort "SteamVR が動いていない" unless overlay.open

handle = overlay.create_dashboard("example.ovr_overlaykit.minimal", "Minimal", 2.4_f32)
abort "タブを作れなかった" unless handle
overlay.enable_pointer(handle, WIDTH, HEIGHT)

count = 0
hits = [] of OvrOverlaykit::Hit
dirty = true

until overlay.quit_requested?
  overlay.input(handle, HEIGHT).clicks.each do |click|
    next unless hit = OvrOverlaykit::Hit.find(hits, click.x, click.y)

    count += 1 if hit.action == "count"
    dirty = true
  end

  # 画素を渡すたびにタブが一瞬消えるので、描き直すのは内容が変わったときだけにする。
  if dirty
    hits.clear
    canvas.clear(theme.roles.background)
    canvas.text(theme.components.margin, 44.0, "Minimal", theme.type.title, theme.roles.text, bold: true)

    x, y, w, h = theme.components.margin, 96.0, 240.0, 64.0
    canvas.fill_rect(x, y, w, h, theme.roles.control, radius: theme.components.control_radius)
    canvas.stroke_rect(x, y, w, h, theme.roles.accent, radius: theme.components.control_radius, line: theme.components.control_border)
    OvrOverlaykit::Text.draw_fitted(canvas, x + w / 2, y + h / 2, "押した回数: #{count}", theme.type.body, theme.roles.text, w - 24.0, align: OvrOverlaykit::Align::Center)
    hits << OvrOverlaykit::Hit.new(x, y, w, h, "count")

    dirty = !overlay.set_raw(handle, canvas.rgba, canvas.pixel_width, canvas.pixel_height)
  end
  sleep 50.milliseconds
end

overlay.destroy(handle)
overlay.close
