require "../spec_helper"

private alias Kit = OvrOverlaykit

private def recording : Kit::RecordingCanvas
  Kit::RecordingCanvas.new(1024, 640)
end

private def row(key : String, kind : Kit::SettingKind, **options) : Kit::Setting
  Kit::Setting.new(key, "行 #{key}", kind, **options)
end

private def actions(hits : Array(Kit::Hit)) : Array(String)
  hits.map(&.action)
end

describe OvrOverlaykit::SettingsColumn do
  describe "#render" do
    it "タブが無ければ何も描かず、最初の行の上端を返す" do
      canvas = recording
      hits = [] of Kit::Hit
      column = Kit::SettingsColumn.new
      column.render(canvas, hits, [] of Kit::SettingsTab).should eq column.rows_top
      canvas.calls.should be_empty
      hits.should be_empty
    end

    it "開いているタブの行だけを描き、最後の行の下端を返す" do
      tabs = [
        Kit::SettingsTab.new("a", "全般", [row("x", Kit::SettingKind::Toggle)]),
        Kit::SettingsTab.new("b", "通知", [row("y", Kit::SettingKind::Toggle), row("z", Kit::SettingKind::Stepper)]),
      ]
      hits = [] of Kit::Hit
      column = Kit::SettingsColumn.new
      bottom = column.render(recording, hits, tabs, "b")
      bottom.should eq column.rows_top + column.style.row_h * 2
      actions(hits).should eq ["tab:a", "tab:b", "set:y:0", "set:z:-1", "set:z:1"]
    end

    it "名前の無いタブを頼まれたら、先頭のタブを開く" do
      tabs = [
        Kit::SettingsTab.new("a", "全般", [row("x", Kit::SettingKind::Toggle)]),
        Kit::SettingsTab.new("b", "通知", [row("y", Kit::SettingKind::Toggle)]),
      ]
      hits = [] of Kit::Hit
      Kit::SettingsColumn.new.render(recording, hits, tabs, "none")
      actions(hits).should contain "set:x:0"
      actions(hits).should_not contain "set:y:0"
    end
  end

  describe "#tabs" do
    it "同じ幅で並べ、押せる場所を隙間なく、重ならずに取る" do
      tabs = %w[a b c d e].map { |key| Kit::SettingsTab.new(key, "タブ #{key}", [] of Kit::Setting) }
      hits = [] of Kit::Hit
      column = Kit::SettingsColumn.new
      column.tabs(recording, hits, tabs, "c")
      area = column.style.area
      hits.map(&.w).uniq!.should eq [(area.w / 5).floor]
      hits.first.x.should eq area.x
      hits.each_cons_pair { |left, right| (left.x + left.w).should eq right.x }
      (hits.last.x + hits.last.w).should be <= area.right
    end

    it "見た目のタブは、押せる場所より左右に狭く描く" do
      tabs = %w[a b].map { |key| Kit::SettingsTab.new(key, key, [] of Kit::Setting) }
      hits = [] of Kit::Hit
      canvas = recording
      column = Kit::SettingsColumn.new
      column.tabs(canvas, hits, tabs, "a")
      shapes = canvas.calls.select(&.kind.==(:fill_rect))
      shapes.size.should eq 2
      shapes[0].x.should eq hits[0].x + column.style.tab_inset
      shapes[0].w.should eq hits[0].w - column.style.tab_inset * 2
    end
  end

  describe "#rows" do
    it "入と切の行は、右の表示だけを押せる" do
      hits = [] of Kit::Hit
      canvas = recording
      column = Kit::SettingsColumn.new
      column.rows(canvas, hits, [row("sound", Kit::SettingKind::Toggle, on: true)])
      style = column.style
      hit = hits.find!(&.action.==("set:sound:0"))
      hit.w.should eq style.toggle_w
      hit.h.should eq style.control_h
      (hit.x + hit.w).should eq style.area.right - style.control_inset
      hit.y.should eq column.rows_top + (style.row_h - style.control_h) / 2
      canvas.texts.should contain "ON"
    end

    it "入と切の文言は、渡した手続きから取る" do
      canvas = recording
      column = Kit::SettingsColumn.new(toggle_label: ->(on : Bool) { on ? "入" : "切" })
      column.rows(canvas, [] of Kit::Hit, [row("sound", Kit::SettingKind::Toggle)])
      canvas.texts.should contain "切"
    end

    it "数値の行と候補の行は、値の左右に前後のボタンを置き、記号を使い分ける" do
      hits = [] of Kit::Hit
      canvas = recording
      column = Kit::SettingsColumn.new
      column.rows(canvas, hits, [
        row("volume", Kit::SettingKind::Stepper, value: "5"),
        row("language", Kit::SettingKind::Choice, value: "日本語"),
      ])
      actions(hits).should eq ["set:volume:-1", "set:volume:1", "set:language:-1", "set:language:1"]
      style = column.style
      (hits[1].x - (hits[0].x + hits[0].w)).should eq style.value_w
      hits[0].w.should eq style.arrow_w
      canvas.texts.should contain "5"
      canvas.texts.should contain "日本語"
      %w[− + ◀ ▶].each { |mark| canvas.texts.should contain mark }
    end

    it "見出しは押せず、見出しの高さだけ下へ進む" do
      hits = [] of Kit::Hit
      canvas = recording
      column = Kit::SettingsColumn.new
      bottom = column.rows(canvas, hits, [
        row("", Kit::SettingKind::Heading),
        row("x", Kit::SettingKind::Toggle),
      ])
      bottom.should eq column.rows_top + column.style.heading_h + column.style.row_h
      actions(hits).should eq ["set:x:0"]
      hits[0].y.should be > column.rows_top + column.style.heading_h
    end

    it "ほかの種類の項目は、項目名だけの行になる" do
      hits = [] of Kit::Hit
      canvas = recording
      Kit::SettingsColumn.new.rows(canvas, hits, [row("memo", Kit::SettingKind::Text, value: "中身")])
      hits.should be_empty
      canvas.texts.should eq ["行 memo"]
    end

    it "渡した上端から並べる" do
      hits = [] of Kit::Hit
      column = Kit::SettingsColumn.new
      column.rows(recording, hits, [row("x", Kit::SettingKind::Toggle)], top: 300.0).should eq 300.0 + column.style.row_h
      hits[0].y.should be >= 300.0
    end

    it "長い項目名は、右の部品に重ならない幅へ収める" do
      canvas = recording
      hits = [] of Kit::Hit
      column = Kit::SettingsColumn.new
      label = "とても長い項目名" * 12
      column.rows(canvas, hits, [Kit::Setting.new("x", label, Kit::SettingKind::Stepper, value: "1")])
      drawn = canvas.calls.find! { |call| call.kind == :text && call.text.starts_with?("とても") }
      drawn.text.should end_with "…"
      (drawn.x + canvas.text_width(drawn.text, drawn.size)).should be <= hits[0].x
    end
  end

  it "Style で渡した寸法で並べる" do
    style = Kit::SettingsColumn::Style.new(area: Kit::Rect.new(100.0, 50.0, 400.0, 500.0), tab_h: 40.0, content_gap: 10.0, row_h: 60.0)
    column = Kit::SettingsColumn.new(style: style)
    column.rows_top.should eq 100.0
    hits = [] of Kit::Hit
    tabs = [Kit::SettingsTab.new("a", "全般", [row("x", Kit::SettingKind::Toggle)])]
    column.render(recording, hits, tabs).should eq 160.0
    hits[0].x.should eq 100.0
    hits[0].w.should eq 400.0
    hits[0].h.should eq 40.0
  end

  it "部品だけを渡したら、列が描く字も部品のテーマで描く" do
    widgets = Kit::Fluent.widgets
    canvas = recording
    tabs = [Kit::SettingsTab.new("a", "全般", [row("x", Kit::SettingKind::Stepper)])]
    Kit::SettingsColumn.new(widgets).render(canvas, [] of Kit::Hit, tabs)
    canvas.calls.find!(&.text.==("行 x")).color.should eq widgets.theme.roles.text
    canvas.calls.any? { |call| call.color == Kit::Theme.default.roles.text }.should be_false
  end
end
