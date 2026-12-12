require "./spec_helper"

private def recording : OvrOverlaykit::RecordingCanvas
  OvrOverlaykit::RecordingCanvas.new(1024, 640)
end

private def fills(canvas : OvrOverlaykit::RecordingCanvas) : Array(OvrOverlaykit::Color)
  canvas.calls.select { |call| call.kind == :fill_rect }.map(&.color)
end

private def strokes(canvas : OvrOverlaykit::RecordingCanvas) : Array(OvrOverlaykit::Color)
  canvas.calls.select { |call| call.kind == :stroke_rect }.map(&.color)
end

private def text_calls(canvas : OvrOverlaykit::RecordingCanvas) : Array(OvrOverlaykit::RecordingCanvas::Call)
  canvas.calls.select { |call| call.kind == :text }
end

describe OvrOverlaykit::Widgets do
  theme = OvrOverlaykit::Theme.default
  roles = theme.roles
  widgets = OvrOverlaykit::Widgets.new(theme)

  describe "#color" do
    it "良し悪しを、テーマの役割の色へ割り当てる" do
      widgets.color(OvrOverlaykit::Tone::Text).should eq roles.text
      widgets.color(OvrOverlaykit::Tone::Muted).should eq roles.muted
      widgets.color(OvrOverlaykit::Tone::Accent).should eq roles.accent
      widgets.color(OvrOverlaykit::Tone::Ok).should eq roles.ok
      widgets.color(OvrOverlaykit::Tone::Warn).should eq roles.warn
      widgets.color(OvrOverlaykit::Tone::Ng).should eq roles.ng
    end

    it "差し替えたテーマの色を使う" do
      custom = theme.copy_with(roles: OvrOverlaykit::Theme::Roles.new(ok: OvrOverlaykit::Color.hex(0x00ff00)))
      OvrOverlaykit::Widgets.new(custom).color(OvrOverlaykit::Tone::Ok).should eq OvrOverlaykit::Color.hex(0x00ff00)
    end
  end

  describe "#button" do
    it "押せるボタンは、縁を強調の色にして、字を本文の色で真ん中に描く" do
      canvas = recording
      widgets.button(canvas, 100.0, 50.0, 200.0, 40.0, "保存")

      fills(canvas).should eq [roles.control]
      strokes(canvas).should eq [roles.accent]
      label = text_calls(canvas).first
      label.text.should eq "保存"
      label.color.should eq roles.text
      {label.x, label.y}.should eq({200.0, 70.0})
    end

    it "押せないボタンは、縁と字の色を落とす" do
      canvas = recording
      widgets.button(canvas, 0.0, 0.0, 200.0, 40.0, "保存", enabled: false)

      strokes(canvas).should eq [roles.line]
      text_calls(canvas).first.color.should eq roles.muted
    end

    it "今押すべきボタンは、強調の色で塗って、字を地の色にする" do
      canvas = recording
      widgets.button(canvas, 0.0, 0.0, 200.0, 40.0, "保存", primary: true)

      fills(canvas).should eq [roles.accent]
      text_calls(canvas).first.color.should eq roles.background
    end

    it "押せないボタンは、今押すべきものとして渡しても塗らない" do
      canvas = recording
      widgets.button(canvas, 0.0, 0.0, 200.0, 40.0, "保存", enabled: false, primary: true)

      fills(canvas).should eq [roles.control]
      text_calls(canvas).first.color.should eq roles.muted
    end

    it "幅に収まらない文言は、枠の中へ収める" do
      canvas = recording
      widgets.button(canvas, 0.0, 0.0, 120.0, 40.0, "とても長い文言のボタンは枠からはみ出さない")

      label = text_calls(canvas).first
      label.text.should end_with "…"
      label.w.should be <= 120.0 - OvrOverlaykit::Widgets::LABEL_PAD * 2
    end
  end

  describe "#danger_button" do
    it "1 回目を押す前は、縁だけを取り消せない操作の色にする" do
      canvas = recording
      widgets.danger_button(canvas, 0.0, 0.0, 200.0, 64.0, "切断")

      fills(canvas).should eq [roles.control]
      strokes(canvas).should eq [roles.danger]
      text_calls(canvas).first.size.should eq theme.type.body
    end

    it "確認を待っている間は、全体を塗って、文言を小さい字で描く" do
      canvas = recording
      widgets.danger_button(canvas, 0.0, 0.0, 200.0, 64.0, "もう一度", armed: true)

      fills(canvas).should eq [roles.danger]
      text_calls(canvas).first.size.should eq theme.type.small
    end

    it "確認を待っている間の字の大きさを、渡した値に替えられる" do
      canvas = recording
      widgets.danger_button(canvas, 0.0, 0.0, 500.0, 52.0, "もう一度", armed: true, armed_size: theme.type.body)

      text_calls(canvas).first.size.should eq theme.type.body
    end

    it "押せないときは、縁と字の色を落とす" do
      canvas = recording
      widgets.danger_button(canvas, 0.0, 0.0, 200.0, 64.0, "切断", enabled: false)

      strokes(canvas).should eq [roles.line]
      text_calls(canvas).first.color.should eq roles.muted
    end
  end

  describe "#toggle" do
    it "入は「働いている」の色で塗り、切は押せる部品の地のままにする" do
      on = recording
      widgets.toggle(on, 0.0, 0.0, 104.0, 42.0, true, "入")
      off = recording
      widgets.toggle(off, 0.0, 0.0, 104.0, 42.0, false, "切")

      fills(on).should eq [roles.ok]
      text_calls(on).first.color.should eq roles.background
      fills(off).should eq [roles.control]
      text_calls(off).first.color.should eq roles.muted
    end
  end

  describe "#stepper" do
    it "戻すボタン、値、進めるボタンを左から並べ、それぞれの左端を返す" do
      canvas = recording
      positions = widgets.stepper(canvas, 100.0, 10.0, 40.0, "1500", 56.0, 132.0)

      positions.should eq({100.0, 156.0, 288.0})
      canvas.texts.should eq ["−", "1500", "+"]
      text_calls(canvas).map(&.x).should eq [128.0, 222.0, 316.0]
    end

    it "渡した記号で描く" do
      canvas = recording
      widgets.stepper(canvas, 0.0, 0.0, 40.0, "左", 48.0, 168.0, {"<", ">"})

      canvas.texts.should eq ["<", "左", ">"]
    end
  end

  describe "#arrow" do
    it "動かせないときは、記号の色を落とす" do
      canvas = recording
      widgets.arrow(canvas, 0.0, 0.0, 56.0, 40.0, ">", enabled: false)

      text_calls(canvas).first.color.should eq roles.muted
    end
  end

  describe "#arrow の幅" do
    it "幅に収まらない記号は、ボタンの中へ収める" do
      canvas = recording
      widgets.arrow(canvas, 0.0, 0.0, 48.0, 40.0, "<<<<", size: 40.0)

      text_calls(canvas).first.w.should be <= 48.0 - OvrOverlaykit::Widgets::ARROW_PAD * 2
    end
  end

  describe "#tab" do
    it "選んでいるタブは強調の色で塗り、字を地の色にする" do
      selected = recording
      widgets.tab(selected, 0.0, 0.0, 140.0, 52.0, "全般", true)
      other = recording
      widgets.tab(other, 0.0, 0.0, 140.0, 52.0, "更新", false)

      fills(selected).should eq [roles.accent]
      text_calls(selected).first.color.should eq roles.background
      fills(other).should eq [roles.panel]
      text_calls(other).first.color.should eq roles.text
    end
  end

  describe "#text_box" do
    it "値を左に寄せて描き、打てない欄は字の色を落とす" do
      canvas = recording
      widgets.text_box(canvas, 100.0, 0.0, 300.0, 38.0, "frame.local")
      disabled = recording
      widgets.text_box(disabled, 100.0, 0.0, 300.0, 38.0, "frame.local", enabled: false)

      label = text_calls(canvas).first
      label.x.should eq 100.0 + OvrOverlaykit::Widgets::TEXT_BOX_PAD
      label.color.should eq roles.text
      text_calls(disabled).first.color.should eq roles.muted
    end
  end

  describe "#panel と #status_dot" do
    it "枠は枠の地の色で、印は良し悪しの色で塗る" do
      canvas = recording
      widgets.panel(canvas, 0.0, 0.0, 300.0, 100.0)
      widgets.status_dot(canvas, 20.0, 20.0, OvrOverlaykit::Tone::Warn)

      fills(canvas).should eq [roles.panel, roles.warn]
      dot = canvas.calls.last
      {dot.x, dot.y, dot.w, dot.h}.should eq({14.0, 14.0, 12.0, 12.0})
    end
  end

  describe "テーマで替える値" do
    it "強調して塗る部品は、テーマが別に指定した地と字の色で描く" do
      ground = OvrOverlaykit::Color.hex(0x106ebe)
      white = OvrOverlaykit::Color.hex(0xffffff)
      custom = OvrOverlaykit::Widgets.new(theme.copy_with(roles: OvrOverlaykit::Theme::Roles.new(accent_ground: ground, accent_text: white)))
      canvas = recording
      custom.button(canvas, 0.0, 0.0, 200.0, 40.0, "保存", primary: true)
      custom.tab(canvas, 0.0, 60.0, 200.0, 40.0, "全般", true)

      fills(canvas).should eq [ground, ground]
      text_calls(canvas).map(&.color).should eq [white, white]
    end

    it "文字を打つ欄は、テーマの縁の太さと余白で描く" do
      custom = OvrOverlaykit::Widgets.new(theme.copy_with(
        components: OvrOverlaykit::Theme::Components.new(text_box_pad: 30.0)))
      canvas = recording
      custom.text_box(canvas, 100.0, 0.0, 300.0, 40.0, "abc")

      text_calls(canvas).first.x.should eq 130.0
    end
  end

  describe "#symbol" do
    it "値を動かすボタンの記号は、symbol を通して描く" do
      canvas = recording
      DotSymbolWidgets.new.arrow(canvas, 0.0, 0.0, 56.0, 40.0, "+")

      text_calls(canvas).should be_empty
      dot = canvas.calls.last
      dot.kind.should eq :fill_rect
      {dot.x, dot.y, dot.w, dot.h}.should eq({24.0, 16.0, 8.0, 8.0})
      dot.color.should eq roles.accent
    end
  end

  it "継いだクラスで、部品の形を差し替えられる" do
    canvas = recording
    SquareToggleWidgets.new.toggle(canvas, 0.0, 0.0, 104.0, 42.0, true, "入")

    canvas.calls.map(&.kind).should eq [:stroke_rect]
  end
end

private class SquareToggleWidgets < OvrOverlaykit::Widgets
  def toggle(
    canvas : OvrOverlaykit::Canvas, x : Float64, y : Float64, width : Float64, height : Float64, on : Bool, label : String,
    size : Float64 = @theme.type.body,
  ) : Nil
    canvas.stroke_rect(x, y, width, height, color(OvrOverlaykit::Tone::Ok))
  end
end

private class DotSymbolWidgets < OvrOverlaykit::Widgets
  def symbol(
    canvas : OvrOverlaykit::Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String,
    size : Float64, color : OvrOverlaykit::Color,
  ) : Nil
    canvas.fill_rect(x + width / 2 - 4.0, y + height / 2 - 4.0, 8.0, 8.0, color, radius: 4.0)
  end
end
