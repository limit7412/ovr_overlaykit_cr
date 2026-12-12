require "../spec_helper"

describe OvrOverlaykit::RecordingCanvas do
  it "切り抜きの始まりと終わりを、描いた順に記録する" do
    canvas = OvrOverlaykit::RecordingCanvas.new(64, 32)
    canvas.clip(16.0, 8.0, 16.0, 8.0) do
      canvas.text(16.0, 12.0, "中", 16.0, OvrOverlaykit::Color.hex(0xffffff))
    end
    canvas.text(0.0, 0.0, "外", 16.0, OvrOverlaykit::Color.hex(0xffffff))

    canvas.calls.map(&.kind).should eq [:clip, :text, :unclip, :text]
    clip = canvas.calls.first
    {clip.x, clip.y, clip.w, clip.h}.should eq({16.0, 8.0, 16.0, 8.0})
  end

  it "切り抜きを書いていない Canvas でも、clip の中身は描く" do
    canvas = OvrOverlaykit::SpecPlainCanvas.new
    canvas.clip(0.0, 0.0, 1.0, 1.0) { canvas.fill_rect(0.0, 0.0, 1.0, 1.0, OvrOverlaykit::Color.hex(0xffffff)) }
    canvas.fills.should eq 1
  end

  it "輪郭の塗りを、描いた先で輪郭を囲む四角として記録する" do
    canvas = OvrOverlaykit::RecordingCanvas.new(64, 32)
    path = OvrOverlaykit::Outline.parse("M1 2H5V4H1Z")
    canvas.fill_outline(path, OvrOverlaykit::Color.hex(0xffffff), 10.0, 20.0, 2.0)
    canvas.fill_outline(OvrOverlaykit::Outline.new, OvrOverlaykit::Color.hex(0xffffff))

    canvas.calls.map(&.kind).should eq [:fill_outline]
    call = canvas.calls.first
    {call.x, call.y, call.w, call.h}.should eq({12.0, 24.0, 8.0, 4.0})
  end

  it "輪郭の塗りを書いていない Canvas では、fill_outline は何も描かない" do
    canvas = OvrOverlaykit::SpecPlainCanvas.new
    canvas.fill_outline(OvrOverlaykit::Outline.parse("M0 0H1V1H0Z"), OvrOverlaykit::Color.hex(0xffffff))
    canvas.fills.should eq 0
  end
end

# 切り抜きを書き足していない、アプリの側の Canvas にあたるもの。
# モジュールの中に置く。抽象メソッドの既定値（Align::Left）を同じ名前で解決させるためである。
module OvrOverlaykit
  class SpecPlainCanvas < Canvas
    getter fills = 0

    def width : Int32
      1
    end

    def height : Int32
      1
    end

    def clear(color : Color) : Nil
    end

    def fill_rect(x : Float64, y : Float64, w : Float64, h : Float64, color : Color, radius : Float64 = 0.0) : Nil
      @fills += 1
    end

    def stroke_rect(x : Float64, y : Float64, w : Float64, h : Float64, color : Color, radius : Float64 = 0.0, line : Float64 = 2.0) : Nil
    end

    def line(x1 : Float64, y1 : Float64, x2 : Float64, y2 : Float64, color : Color, width : Float64 = 2.0) : Nil
    end

    def arc(cx : Float64, cy : Float64, radius : Float64, from : Float64, to : Float64, color : Color, width : Float64 = 2.0) : Nil
    end

    def text(x : Float64, y : Float64, text : String, size : Float64, color : Color, bold : Bool = false, align : Align = Align::Left) : Nil
    end

    def text_width(text : String, size : Float64, bold : Bool = false) : Float64
      0.0
    end

    def rgba : Bytes
      Bytes.new(4)
    end
  end

  describe "#shadow_rect" do
    it "外から内へ、少しずつ小さい四角を重ねて描く" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 200)
      canvas.shadow_rect(40.0, 40.0, 100.0, 60.0, OvrOverlaykit::Color.new(0.0, 0.0, 0.0, 0.5), radius: 8.0, blur: 4.0, dy: 2.0)

      canvas.calls.map(&.kind).should eq [:fill_rect] * 4
      outer = canvas.calls.first
      {outer.x, outer.y, outer.w, outer.h}.should eq({37.0, 39.0, 106.0, 66.0})
      inner = canvas.calls.last
      {inner.x, inner.y, inner.w, inner.h}.should eq({40.0, 42.0, 100.0, 60.0})
    end

    it "重ねた結果の濃さが、渡した色の濃さになる" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 200)
      canvas.shadow_rect(40.0, 40.0, 100.0, 60.0, OvrOverlaykit::Color.new(0.0, 0.0, 0.0, 0.5), blur: 4.0)

      rest = canvas.calls.reduce(1.0) { |left, call| left * (1.0 - call.color.a) }
      (1.0 - rest).should be_close(0.5, 1e-9)
    end

    it "ぼかしの幅が 0 なら、四角を 1 枚だけ描く" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 200)
      canvas.shadow_rect(40.0, 40.0, 100.0, 60.0, OvrOverlaykit::Color.new(0.0, 0.0, 0.0, 0.5), blur: 0.0)

      canvas.calls.size.should eq 1
      canvas.calls.first.color.a.should be_close(0.5, 1e-9)
    end

    it "ぼかしの幅が広くても、重ねる枚数は SHADOW_STEPS までにする" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 200)
      canvas.shadow_rect(40.0, 40.0, 100.0, 60.0, OvrOverlaykit::Color.new(0.0, 0.0, 0.0, 0.5), blur: 40.0)

      canvas.calls.size.should eq OvrOverlaykit::Canvas::SHADOW_STEPS
    end
  end
end
