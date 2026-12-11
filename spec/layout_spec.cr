require "./spec_helper"

private def rect(x, y, w, h) : OvrOverlaykit::Rect
  OvrOverlaykit::Rect.new(x.to_f, y.to_f, w.to_f, h.to_f)
end

private def fixed(size) : OvrOverlaykit::Layout::Track
  OvrOverlaykit::Layout.fixed(size.to_f)
end

private def flex(weight = 1, min = 0) : OvrOverlaykit::Layout::Track
  OvrOverlaykit::Layout.flex(weight.to_f, min.to_f)
end

describe OvrOverlaykit::Rect do
  it "端と中心を答える" do
    area = rect(10, 20, 100, 40)
    area.right.should eq 110.0
    area.bottom.should eq 60.0
    area.center_x.should eq 60.0
    area.center_y.should eq 40.0
    area.xywh.should eq({10.0, 20.0, 100.0, 40.0})
  end

  it "内側へ寄せ、外側へ広げる" do
    rect(10, 20, 100, 40).inset(8.0).should eq rect(18, 28, 84, 24)
    rect(10, 20, 100, 40).inset(8.0, 4.0).should eq rect(18, 24, 84, 32)
    rect(10, 20, 100, 40).expand(8.0, 4.0).should eq rect(2, 16, 116, 48)
  end

  it "寄せすぎたら、大きさを 0 にして中央に置く" do
    rect(10, 20, 100, 40).inset(30.0).should eq rect(40, 40, 40, 0)
  end

  it "上と下から切り出す" do
    area = rect(0, 0, 100, 100)
    area.take_top(30.0).should eq rect(0, 0, 100, 30)
    area.drop_top(30.0).should eq rect(0, 30, 100, 70)
    area.take_bottom(30.0).should eq rect(0, 70, 100, 30)
    area.drop_bottom(30.0).should eq rect(0, 0, 100, 70)
    area.take_top(500.0).should eq area
    area.drop_top(500.0).should eq rect(0, 100, 100, 0)
  end

  it "中に揃えて置く" do
    area = rect(0, 0, 100, 40)
    area.place(20.0, 10.0).should eq rect(40, 15, 20, 10)
    area.place(20.0, 10.0, OvrOverlaykit::Align::Left).should eq rect(0, 15, 20, 10)
    area.place(20.0, 10.0, OvrOverlaykit::Align::Right).should eq rect(80, 15, 20, 10)
    area.place(500.0, 500.0).should eq area
  end

  it "押せる場所にする" do
    hit = rect(10, 20, 100, 40).hit("save")
    hit.should eq OvrOverlaykit::Hit.new(10.0, 20.0, 100.0, 40.0, "save")
    hit.contains?(10.0, 20.0).should be_true
    rect(10, 20, 100, 40).contains?(110.0, 20.0).should be_false
  end
end

describe OvrOverlaykit::Layout do
  describe ".row" do
    it "決まった大きさを取り、残りを分け合う" do
      cells = OvrOverlaykit::Layout.row(rect(10, 20, 400, 40), [fixed(100), flex, fixed(60)], gap: 10.0)
      cells.should eq [rect(10, 20, 100, 40), rect(120, 20, 220, 40), rect(350, 20, 60, 40)]
    end

    it "残りを重みで分ける" do
      cells = OvrOverlaykit::Layout.row(rect(0, 0, 300, 10), [flex(1), flex(2)])
      cells.map(&.w).should eq [100.0, 200.0]
    end

    it "下限を下回る flex は下限で固定し、残りを分け直す" do
      cells = OvrOverlaykit::Layout.row(rect(0, 0, 300, 10), [flex(1, 120), flex(3)])
      cells.map(&.w).should eq [120.0, 180.0]
    end

    it "入り切らなくても縮めず、外へはみ出して並べる" do
      cells = OvrOverlaykit::Layout.row(rect(0, 0, 100, 10), [fixed(80), fixed(80), flex(1, 20)], gap: 10.0)
      cells.map(&.x).should eq [0.0, 90.0, 180.0]
      cells.map(&.w).should eq [80.0, 80.0, 20.0]
    end

    it "並びが空なら、何も返さない" do
      OvrOverlaykit::Layout.row(rect(0, 0, 100, 10), [] of OvrOverlaykit::Layout::Track).should be_empty
    end
  end

  it "縦に並べて分ける" do
    cells = OvrOverlaykit::Layout.column(rect(10, 20, 100, 200), [fixed(40), flex], gap: 10.0)
    cells.should eq [rect(10, 20, 100, 40), rect(10, 70, 100, 150)]
  end

  it "格子に分ける" do
    grid = OvrOverlaykit::Layout.grid(rect(0, 0, 210, 110), [flex, flex], [fixed(50), fixed(50)], 10.0)
    grid.should eq [
      [rect(0, 0, 100, 50), rect(110, 0, 100, 50)],
      [rect(0, 60, 100, 50), rect(110, 60, 100, 50)],
    ]
  end

  it "同じ高さの行を並べる" do
    rows = OvrOverlaykit::Layout.rows(rect(10, 20, 100, 200), 3, 40.0, 5.0)
    rows.should eq [rect(10, 20, 100, 40), rect(10, 65, 100, 40), rect(10, 110, 100, 40)]
    OvrOverlaykit::Layout.rows(rect(0, 0, 1, 1), -1, 40.0).should be_empty
  end

  it "幾つ入るかを数える" do
    OvrOverlaykit::Layout.fit(200.0, 40.0, 5.0).should eq 4
    OvrOverlaykit::Layout.fit(175.0, 40.0, 5.0).should eq 4
    OvrOverlaykit::Layout.fit(174.0, 40.0, 5.0).should eq 3
    OvrOverlaykit::Layout.fit(39.0, 40.0).should eq 0
    OvrOverlaykit::Layout.fit(100.0, 0.0).should eq 0
  end

  it "画面の大きさが変わっても、同じ並びで分け直せる" do
    tracks = [fixed(100), flex, fixed(100)]
    small = OvrOverlaykit::Layout.row(rect(0, 0, 800, 10), tracks)
    large = OvrOverlaykit::Layout.row(rect(0, 0, 1600, 10), tracks)
    small.map(&.w).should eq [100.0, 600.0, 100.0]
    large.map(&.w).should eq [100.0, 1400.0, 100.0]
  end
end

describe OvrOverlaykit::Widgets do
  it "文言を小さくせずに収める幅を答える" do
    canvas = OvrOverlaykit::RecordingCanvas.new(400, 100)
    widgets = OvrOverlaykit::Widgets.new
    # RecordingCanvas は、1 字を字の大きさの半分として数える。
    widgets.label_width(canvas, "保存する", 20.0).should eq 4 * 10.0 + OvrOverlaykit::Widgets::LABEL_PAD * 2

    width = widgets.label_width(canvas, "保存する", 20.0)
    widgets.button(canvas, 0.0, 0.0, width, widgets.control_height, "保存する", size: 20.0)
    canvas.calls.last.size.should eq 20.0
    canvas.texts.should eq ["保存する"]
  end
end
