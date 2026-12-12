require "./spec_helper"

describe OvrOverlaykit::Theme do
  it "既定の値は、2 つのアプリの画面が使ってきた値である" do
    theme = OvrOverlaykit::Theme.default
    theme.roles.background.should eq OvrOverlaykit::Color.hex(0x15171c)
    theme.roles.panel.should eq OvrOverlaykit::Color.hex(0x1f232b)
    theme.roles.control.should eq OvrOverlaykit::Color.hex(0x2a2f39)
    theme.roles.line.should eq OvrOverlaykit::Color.hex(0x333944)
    theme.roles.text.should eq OvrOverlaykit::Color.hex(0xe8eaee)
    theme.roles.muted.should eq OvrOverlaykit::Color.hex(0x9aa3b2)
    theme.roles.accent.should eq OvrOverlaykit::Color.hex(0x5aa9ff)
    theme.roles.ok.should eq OvrOverlaykit::Color.hex(0x4cc38a)
    theme.roles.warn.should eq OvrOverlaykit::Color.hex(0xe5b454)
    theme.roles.ng.should eq OvrOverlaykit::Color.hex(0xef6b6b)
    theme.roles.danger.should eq OvrOverlaykit::Color.hex(0xd9534f)
    {theme.type.title, theme.type.heading, theme.type.body, theme.type.small}.should eq({26.0, 22.0, 20.0, 16.0})
    theme.components.margin.should eq 24.0
    {theme.components.panel_radius, theme.components.control_radius, theme.components.tab_radius}.should eq({14.0, 10.0, 12.0})
    theme.components.control_border.should eq 2.0
  end

  it "既定の値は、VR で守る寸法の下限を守っている" do
    OvrOverlaykit::Theme.default.violations.should be_empty
  end

  it "小さすぎる字と部品を見つける" do
    theme = OvrOverlaykit::Theme.default.copy_with(
      type: OvrOverlaykit::Theme::Type.new(small: 12.0),
      components: OvrOverlaykit::Theme::Components.new(control_height: 24.0))
    found = theme.violations
    found.size.should eq 2
    found[0].should contain "type.small"
    found[1].should contain "components.control_height"
  end

  it "地との明るさの差が足りない字の色を見つける" do
    theme = OvrOverlaykit::Theme.default.copy_with(
      roles: OvrOverlaykit::Theme::Roles.new(muted: OvrOverlaykit::Color.hex(0x444444)))
    theme.violations.select(&.includes?("roles.muted")).size.should eq 3
  end

  it "強調して塗る部品の色は、指定しなければ強調の色と背景の色になる" do
    roles = OvrOverlaykit::Theme.default.roles
    roles.accent_ground.should be_nil
    roles.accent_text.should be_nil
    roles.filled_accent.should eq roles.accent
    roles.filled_accent_text.should eq roles.background
  end

  it "強調して塗る部品の色を、強調の色とは別に指定できる" do
    ground = OvrOverlaykit::Color.hex(0x106ebe)
    white = OvrOverlaykit::Color.hex(0xffffff)
    roles = OvrOverlaykit::Theme::Roles.new(accent_ground: ground, accent_text: white)
    roles.filled_accent.should eq ground
    roles.filled_accent_text.should eq white
    roles.accent.should eq OvrOverlaykit::Theme.default.roles.accent
  end

  it "強調して塗る部品の字と地の、明るさの差が足りない組を見つける" do
    theme = OvrOverlaykit::Theme.default.copy_with(
      roles: OvrOverlaykit::Theme::Roles.new(accent_text: OvrOverlaykit::Color.hex(0xffffff)))
    found = theme.violations
    found.size.should eq 1
    found[0].should contain "roles.filled_accent_text"
  end

  it "部品の余白の既定は、部品が持っていた値である" do
    parts = OvrOverlaykit::Theme.default.components
    {parts.label_pad, parts.arrow_pad, parts.text_box_border, parts.text_box_pad}.should eq({8.0, 4.0, 1.0, 10.0})
    parts.label_pad.should eq OvrOverlaykit::Widgets::LABEL_PAD
    parts.arrow_pad.should eq OvrOverlaykit::Widgets::ARROW_PAD
    parts.text_box_border.should eq OvrOverlaykit::Widgets::TEXT_BOX_BORDER
    parts.text_box_pad.should eq OvrOverlaykit::Widgets::TEXT_BOX_PAD
  end

  it "明るさの比は、白と黒で 21、同じ色で 1 になる" do
    white = OvrOverlaykit::Color.hex(0xffffff)
    black = OvrOverlaykit::Color.hex(0x000000)
    OvrOverlaykit::Theme.contrast(white, black).should be_close(21.0, 0.01)
    OvrOverlaykit::Theme.contrast(black, white).should be_close(21.0, 0.01)
    OvrOverlaykit::Theme.contrast(white, white).should eq 1.0
  end
end

describe OvrOverlaykit::Color do
  it "16 進の値から成分を作る" do
    color = OvrOverlaykit::Color.hex(0xff8000, 0.5)
    color.r.should eq 1.0
    color.g.should be_close(0.502, 0.001)
    color.b.should eq 0.0
    color.a.should eq 0.5
  end
end
