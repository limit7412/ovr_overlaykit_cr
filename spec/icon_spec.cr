require "./spec_helper"

describe OvrOverlaykit::Icon do
  it "枠の大きさに合わせて、輪郭を拡大して描く" do
    icon = OvrOverlaykit::Icon.new(24.0, "M6 6H18V18H6Z")
    canvas = OvrOverlaykit::RecordingCanvas.new(200, 200)
    color = OvrOverlaykit::Color.hex(0x5aa9ff)
    icon.draw(canvas, 10.0, 20.0, 48.0, color)
    call = canvas.calls.last
    call.kind.should eq :fill_outline
    {call.x, call.y, call.w, call.h}.should eq({22.0, 32.0, 24.0, 24.0})
    call.color.should eq color
  end

  it "中心を指定して描ける" do
    icon = OvrOverlaykit::Icon.new(24.0, "M0 0H24V24H0Z")
    canvas = OvrOverlaykit::RecordingCanvas.new(200, 200)
    icon.draw_centered(canvas, 100.0, 50.0, 40.0, OvrOverlaykit::Color.hex(0xffffff))
    call = canvas.calls.last
    {call.x, call.y, call.w, call.h}.should eq({80.0, 30.0, 40.0, 40.0})
  end
end

describe OvrOverlaykit::FluentIcons do
  it "どのアイコンも輪郭を読め、枠の中に収まる" do
    OvrOverlaykit::FluentIcons::ALL.should_not be_empty
    OvrOverlaykit::FluentIcons::ALL.each do |name, icon|
      bounds = icon.outline.bounds || fail "#{name} の輪郭が空である"
      bounds.x.should be >= 0.0
      bounds.y.should be >= 0.0
      bounds.right.should be <= icon.size
      bounds.bottom.should be <= icon.size
    end
  end

  it "線と塗りの両方を持つ" do
    names = OvrOverlaykit::FluentIcons::ALL.keys
    names.select(&.ends_with?("_regular")).map(&.rchop("_regular")).sort!.should eq names.select(&.ends_with?("_filled")).map(&.rchop("_filled")).sort!
  end
end
