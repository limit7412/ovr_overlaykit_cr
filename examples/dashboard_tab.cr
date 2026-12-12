# SteamVR の起動と終了に合わせて、タブを作り直す。Linux で動かす。
#
#   crystal run examples/dashboard_tab.cr
#
# SteamVR より先に起動してよい。SteamVR を終了しても動き続け、起動し直されたらタブを出し直す。
# Ctrl+C で終わる。
require "../src/ovr_overlaykit_cr"

WIDTH  = 1024
HEIGHT =  640

theme = OvrOverlaykit::Theme.default
widgets = OvrOverlaykit::Widgets.new(theme)
overlay = OvrOverlaykit::OpenVROverlay.new
canvas = OvrOverlaykit::CairoCanvas.create(WIDTH, HEIGHT)
abort "libcairo を読み込めなかった" unless canvas

count = 0
hits = [] of OvrOverlaykit::Hit
dirty = true

tab = OvrOverlaykit::DashboardTab.new(overlay, "example.ovr_overlaykit.tab", "Example", 2.4_f32)
# タブを作り直したときも呼ばれる。新しいタブへ、画面を渡し直す。
tab.on_create = ->(handle : UInt64) do
  overlay.enable_pointer(handle, WIDTH, HEIGHT)
  dirty = true
  nil
end

running = true
Signal::INT.trap { running = false }

while running
  # SteamVR が動いていない間と、タブを作り直している間は nil が返る。
  if handle = tab.tick
    overlay.input(handle, HEIGHT).clicks.each do |click|
      next unless hit = OvrOverlaykit::Hit.find(hits, click.x, click.y)

      count += 1 if hit.action == "count"
      dirty = true
    end

    if dirty
      hits.clear
      canvas.clear(theme.roles.background)
      button = OvrOverlaykit::Rect.new(theme.components.margin, 96.0, 320.0, widgets.control_height)
      widgets.button(canvas, *button.xywh, "押した回数: #{count}", primary: true)
      hits << button.hit("count")
      dirty = !overlay.set_raw(handle, canvas.rgba, canvas.pixel_width, canvas.pixel_height)
    end
  end
  sleep 50.milliseconds
end

# タブを残したまま OpenVR を閉じない。
tab.release
