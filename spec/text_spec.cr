require "./spec_helper"

# 文字の幅を測った回数も数える Canvas。
private class CountingCanvas < OvrOverlaykit::RecordingCanvas
  getter measured = 0

  def text_width(text : String, size : Float64, bold : Bool = false) : Float64
    @measured += 1
    super
  end
end

describe OvrOverlaykit::Text do
  describe ".fit" do
    it "収まる文字列はそのまま返す" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 100)
      OvrOverlaykit::Text.fit(canvas, "abcd", 20.0, 100.0).should eq({"abcd", 20.0})
    end

    it "少しだけ収まらない文字列は、字を小さくする" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 100)
      text, size = OvrOverlaykit::Text.fit(canvas, "a" * 11, 20.0, 100.0)
      text.should eq "a" * 11
      size.should be < 20.0
      size.should be >= 20.0 * OvrOverlaykit::Text::MIN_FIT_RATIO
      canvas.text_width(text, size).should be <= 100.0
    end

    it "小さくしても収まらない文字列は、末尾を切る" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 100)
      text, size = OvrOverlaykit::Text.fit(canvas, "a" * 40, 20.0, 100.0)
      text.should end_with "…"
      text.size.should be < 40
      canvas.text_width(text, size).should be <= 100.0
      # もう 1 字残すと収まらない。
      canvas.text_width(text + "a", size).should be > 100.0
    end

    it "とても長い文字列でも、測る回数は長さに比例しない" do
      canvas = CountingCanvas.new(200, 100)
      OvrOverlaykit::Text.fit(canvas, "a" * 100_000, 20.0, 100.0)[0].should end_with "…"
      canvas.measured.should be < 20
    end

    it "1 字も収まらなければ「…」だけを返す" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 100)
      OvrOverlaykit::Text.fit(canvas, "abcdef", 20.0, 1.0)[0].should eq "…"
    end
  end

  describe ".draw_fitted" do
    it "収めた文字列を、収めた大きさで描く" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 100)
      color = OvrOverlaykit::Theme.default.roles.text
      OvrOverlaykit::Text.draw_fitted(canvas, 0.0, 10.0, "a" * 40, 20.0, color, 100.0)
      call = canvas.calls.last
      call.text.should end_with "…"
      call.w.should be <= 100.0
    end
  end

  describe ".wrap" do
    it "幅に収まる行へ、字の単位で折り返す" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 100)
      # 1 字の幅は 10 なので、幅 50 には 5 字が入る。
      OvrOverlaykit::Text.wrap(canvas, "abcdefghijkl", 20.0, 50.0).should eq ["abcde", "fghij", "kl"]
    end

    it "改行でも分け、空の行を残す" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 100)
      OvrOverlaykit::Text.wrap(canvas, "ab\n\ncd", 20.0, 50.0).should eq ["ab", "", "cd"]
    end

    it "1 字も収まらない幅でも、1 字ずつ進む" do
      canvas = OvrOverlaykit::RecordingCanvas.new(200, 100)
      OvrOverlaykit::Text.wrap(canvas, "abc", 20.0, 1.0).should eq ["a", "b", "c"]
    end

    it "改行の無い長い文でも、測る回数は長さの二乗にならない" do
      canvas = CountingCanvas.new(200, 100)
      lines = OvrOverlaykit::Text.wrap(canvas, "a" * 5_000, 20.0, 500.0)
      lines.size.should eq 100
      canvas.measured.should be < 100 * 12
    end
  end
end

describe OvrOverlaykit::RecordingCanvas do
  it "描いた文字を順に記録し、描き始めで記録を捨てる" do
    canvas = OvrOverlaykit::RecordingCanvas.new(200, 100)
    color = OvrOverlaykit::Theme.default.roles.text
    canvas.text(0.0, 0.0, "前の画面", 20.0, color)
    canvas.clear(color)
    canvas.text(0.0, 0.0, "一", 20.0, color)
    canvas.fill_rect(1.0, 2.0, 3.0, 4.0, color)
    canvas.text(0.0, 0.0, "二", 20.0, color)

    canvas.texts.should eq ["一", "二"]
    canvas.calls.map(&.kind).should eq [:clear, :text, :fill_rect, :text]
    canvas.rgba.size.should eq 200 * 100 * 4
  end
end

describe OvrOverlaykit::IconFrame do
  it "版の名前に -test が付くときだけ、色を入れ替える" do
    OvrOverlaykit::IconFrame.inverted?("1.2.3").should be_false
    OvrOverlaykit::IconFrame.inverted?("0.1.0-dev").should be_false
    OvrOverlaykit::IconFrame.inverted?("1.2.3-test4").should be_true
  end

  it "地を描いてから、印の色と寸法をブロックへ渡す" do
    canvas = OvrOverlaykit::RecordingCanvas.new(128, 128)
    theme = OvrOverlaykit::Theme.default
    given = nil.as({OvrOverlaykit::Color, Float64, Float64}?)
    OvrOverlaykit::IconFrame.render(canvas) { |glyph, size, stroke| given = {glyph, size, stroke} }

    given.should eq({theme.roles.accent, 128.0, 128.0 * OvrOverlaykit::IconFrame::STROKE})
    canvas.calls.map(&.kind).should eq [:clear, :fill_rect]
    canvas.calls[1].color.should eq theme.roles.panel
  end

  it "入れ替えると、地が強調の色に、印が枠の色になる" do
    canvas = OvrOverlaykit::RecordingCanvas.new(128, 128)
    theme = OvrOverlaykit::Theme.default
    glyph_color = nil.as(OvrOverlaykit::Color?)
    OvrOverlaykit::IconFrame.render(canvas, inverted: true) { |glyph, _size, _stroke| glyph_color = glyph }

    glyph_color.should eq theme.roles.panel
    canvas.calls[1].color.should eq theme.roles.accent
  end
end
