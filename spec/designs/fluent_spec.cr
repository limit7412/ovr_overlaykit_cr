require "../spec_helper"

private alias Kit = OvrOverlaykit
private alias Tokens = OvrOverlaykit::Fluent::Tokens

private def recording : Kit::RecordingCanvas
  Kit::RecordingCanvas.new(1024, 640)
end

private def kinds(canvas : Kit::RecordingCanvas) : Array(Symbol)
  canvas.calls.map(&.kind)
end

describe OvrOverlaykit::Fluent do
  describe ".theme" do
    it "VR で守る寸法と明るさの差の下限を守っている" do
      Kit::Fluent.theme.violations.should be_empty
    end

    it "色と角の丸みは Fluent の値、字の大きさと部品の高さは既定の値である" do
      theme = Kit::Fluent.theme
      default = Kit::Theme.default
      theme.roles.background.should eq Kit::Color.hex(0x1f1f1f)
      theme.roles.panel.should eq Kit::Color.hex(0x292929)
      theme.roles.accent.should eq Kit::Color.hex(0x2899f5)
      theme.roles.filled_accent.should eq Kit::Color.hex(0x106ebe)
      theme.roles.filled_accent_text.should eq Kit::Color.hex(0xffffff)
      {theme.components.panel_radius, theme.components.control_radius, theme.components.control_border}.should eq({8.0, 4.0, 1.0})
      theme.type.should eq default.type
      theme.components.control_height.should eq default.components.control_height
    end

    it "既定のテーマは変えない" do
      Kit::Fluent.theme
      Kit::Theme.default.roles.background.should eq Kit::Color.hex(0x15171c)
    end
  end

  describe ".widgets" do
    it "Fluent のテーマを持つ、Fluent の形の部品を返す" do
      widgets = Kit::Fluent.widgets
      widgets.should be_a Kit::Fluent::Widgets
      widgets.theme.should eq Kit::Fluent.theme
    end

    it "渡したテーマを使う" do
      theme = Kit::Fluent.theme.copy_with(type: Kit::Theme::Type.new(body: 24.0))
      Kit::Fluent.widgets(theme).theme.type.body.should eq 24.0
    end
  end

  describe OvrOverlaykit::Fluent::Widgets do
    widgets = Kit::Fluent.widgets
    roles = widgets.theme.roles

    it "枠は、影を 2 つ落としてから地を塗る" do
      canvas = recording
      widgets.panel(canvas, 100.0, 100.0, 300.0, 200.0)

      kinds(canvas).uniq.should eq [:fill_rect]
      ground = canvas.calls.last
      {ground.x, ground.y, ground.w, ground.h}.should eq({100.0, 100.0, 300.0, 200.0})
      ground.color.should eq roles.panel
      shadows = canvas.calls[0...-1]
      shadows.size.should eq 6
      shadows.all? { |call| call.color.a < 0.3 }.should be_true
      # 下へ落ちる影は、枠の下端より下まで届く。
      shadows.max_of { |call| call.y + call.h }.should be > 300.0
    end

    it "ふつうのボタンは細い縁で囲み、今押すべきボタンだけを塗る" do
      canvas = recording
      widgets.button(canvas, 0.0, 0.0, 200.0, 42.0, "閉じる")
      kinds(canvas).should eq [:fill_rect, :stroke_rect, :text]
      canvas.calls[0].color.should eq roles.control
      canvas.calls[1].color.should eq Tokens::NEUTRAL_STROKE_1
      canvas.calls[2].color.should eq roles.text

      canvas = recording
      widgets.button(canvas, 0.0, 0.0, 200.0, 42.0, "保存", primary: true)
      kinds(canvas).should eq [:fill_rect, :text]
      canvas.calls[0].color.should eq Tokens::BRAND_BACKGROUND
      canvas.calls[1].color.should eq Tokens::NEUTRAL_FOREGROUND_ON_BRAND
    end

    it "押せないボタンは、地、縁、字の色を落とす" do
      canvas = recording
      widgets.button(canvas, 0.0, 0.0, 200.0, 42.0, "保存", enabled: false, primary: true)
      canvas.calls.map(&.color).should eq [
        Tokens::NEUTRAL_BACKGROUND_DISABLED, Tokens::NEUTRAL_STROKE_DISABLED, Tokens::NEUTRAL_FOREGROUND_DISABLED,
      ]
    end

    it "確認を待つボタンは、取り消せない操作の色で塗る" do
      canvas = recording
      widgets.danger_button(canvas, 0.0, 0.0, 200.0, 42.0, "切断")
      canvas.calls[1].color.should eq roles.ng

      canvas = recording
      widgets.danger_button(canvas, 0.0, 0.0, 200.0, 42.0, "もう一度押す", armed: true)
      kinds(canvas).should eq [:fill_rect, :text]
      canvas.calls[0].color.should eq roles.danger
    end

    it "入のスイッチは、右に寄せて塗り、つまみを右へ置く" do
      canvas = recording
      widgets.toggle(canvas, 100.0, 0.0, 200.0, 40.0, true, "ON")

      track, knob, label = canvas.calls
      {track.kind, track.x, track.y, track.w, track.h}.should eq({:fill_rect, 252.0, 8.0, 48.0, 24.0})
      track.color.should eq roles.accent
      knob.kind.should eq :fill_rect
      (knob.x + knob.w / 2).should be > track.x + track.w / 2
      label.text.should eq "ON"
      label.color.should eq roles.text
      label.x.should eq 244.0
    end

    it "切のスイッチは、縁だけを描き、つまみを左へ置く" do
      canvas = recording
      widgets.toggle(canvas, 100.0, 0.0, 200.0, 40.0, false, "OFF")

      track, knob, label = canvas.calls
      track.kind.should eq :stroke_rect
      (knob.x + knob.w / 2).should be < track.x + track.w / 2
      label.color.should eq roles.muted
    end

    it "幅が狭いスイッチは、文言を省く" do
      canvas = recording
      widgets.toggle(canvas, 0.0, 0.0, 48.0, 40.0, true, "ON")
      kinds(canvas).should eq [:fill_rect, :fill_rect]
    end

    it "値を動かすボタンの記号は、アイコンで描く" do
      {"−", "-", "+", "<", "◀", ">", "▶", "▲", "▼"}.each do |label|
        canvas = recording
        widgets.arrow(canvas, 0.0, 0.0, 56.0, 42.0, label)
        kinds(canvas).should eq [:fill_rect, :stroke_rect, :fill_outline]
        canvas.calls.last.color.should eq roles.text
      end
    end

    it "アイコンは、ボタンの真ん中に、余白を残して描く" do
      canvas = recording
      widgets.arrow(canvas, 100.0, 50.0, 56.0, 42.0, "+", size: 40.0)

      icon = canvas.calls.last
      (icon.x >= 104.0 && icon.x + icon.w <= 152.0).should be_true
      (icon.y >= 54.0 && icon.y + icon.h <= 88.0).should be_true
      (icon.x + icon.w / 2).should be_close(128.0, 0.5)
      (icon.y + icon.h / 2).should be_close(71.0, 0.5)
    end

    it "知らない記号は、字のまま描く" do
      canvas = recording
      widgets.arrow(canvas, 0.0, 0.0, 56.0, 42.0, "次")
      kinds(canvas).should eq [:fill_rect, :stroke_rect, :text]
      canvas.calls.last.text.should eq "次"
    end

    it "押せない記号のボタンは、縁と記号の色を落とす" do
      canvas = recording
      widgets.arrow(canvas, 0.0, 0.0, 56.0, 42.0, "+", enabled: false)
      canvas.calls[1].color.should eq Tokens::NEUTRAL_STROKE_DISABLED
      canvas.calls[2].color.should eq Tokens::NEUTRAL_FOREGROUND_DISABLED
    end

    it "選んでいるタブは、塗らずに下線で示す" do
      canvas = recording
      widgets.tab(canvas, 0.0, 0.0, 120.0, 40.0, "全般", true)
      kinds(canvas).should eq [:text, :fill_rect]
      line = canvas.calls.last
      {line.x, line.y, line.w, line.h}.should eq({12.0, 37.0, 96.0, 3.0})
      line.color.should eq roles.accent

      canvas = recording
      widgets.tab(canvas, 0.0, 0.0, 120.0, 40.0, "通知", false)
      kinds(canvas).should eq [:text]
    end

    it "文字を打つ欄は、下の縁だけを明るくする" do
      canvas = recording
      widgets.text_box(canvas, 0.0, 0.0, 300.0, 42.0, "abc")
      kinds(canvas).should eq [:fill_rect, :stroke_rect, :fill_rect, :text]
      edge = canvas.calls[2]
      {edge.x, edge.y, edge.w, edge.h}.should eq({4.0, 41.0, 292.0, 1.0})
      edge.color.should eq Tokens::NEUTRAL_STROKE_ACCESSIBLE
      canvas.calls.last.x.should eq 12.0

      canvas = recording
      widgets.text_box(canvas, 0.0, 0.0, 300.0, 42.0, "abc", enabled: false)
      kinds(canvas).should eq [:fill_rect, :stroke_rect, :text]
    end

    it "書き換えていない部品は、既定の形のまま Fluent の色で描く" do
      canvas = recording
      widgets.status_dot(canvas, 20.0, 20.0, Kit::Tone::Ok)
      canvas.calls.last.color.should eq Tokens::STATUS_SUCCESS_FOREGROUND_1
    end

    it "設定の画面を、押せる場所を変えずに描ける" do
      tabs = [Kit::SettingsTab.new("a", "全般", [
        Kit::Setting.new("x", "行 x", Kit::SettingKind::Toggle),
        Kit::Setting.new("y", "行 y", Kit::SettingKind::Stepper),
      ])]
      default_hits = [] of Kit::Hit
      Kit::SettingsPage.new.render(recording, default_hits, tabs)
      fluent_hits = [] of Kit::Hit
      Kit::SettingsPage.new(widgets).render(recording, fluent_hits, tabs)

      fluent_hits.should eq default_hits
    end
  end
end
