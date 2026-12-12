require "../spec_helper"

private alias Kit = OvrOverlaykit

private def recording : Kit::RecordingCanvas
  Kit::RecordingCanvas.new(1024, 640)
end

private def row(key : String, kind : Kit::SettingKind, **options) : Kit::Setting
  Kit::Setting.new(key, "行 #{key}", kind, **options)
end

private def one_tab(settings : Array(Kit::Setting)) : Array(Kit::SettingsTab)
  [Kit::SettingsTab.new("general", "全般", settings)]
end

private def actions(hits : Array(Kit::Hit)) : Array(String)
  hits.map(&.action)
end

describe OvrOverlaykit::SettingsPage do
  describe "#render" do
    it "タブが無ければ何も描かない" do
      canvas = recording
      hits = [] of Kit::Hit
      Kit::SettingsPage.new.render(canvas, hits, [] of Kit::SettingsTab)
      canvas.calls.should be_empty
      hits.should be_empty
    end

    it "タブを横に並べ、幅いっぱいに配る" do
      tabs = [
        Kit::SettingsTab.new("a", "全般", [] of Kit::Setting),
        Kit::SettingsTab.new("b", "通知の設定", [] of Kit::Setting),
      ]
      hits = [] of Kit::Hit
      page = Kit::SettingsPage.new
      page.render(recording, hits, tabs, tab: "b")
      actions(hits).should eq ["tab:a", "tab:b"]
      area = page.style.area
      hits[0].x.should eq area.x
      (hits[1].x + hits[1].w).should be_close(area.right, 1e-9)
      # 名前の長いタブのほうが広い。
      hits[1].w.should be > hits[0].w
    end

    it "名前の無いタブを頼まれたら、先頭のタブを開く" do
      tabs = [
        Kit::SettingsTab.new("a", "全般", [row("x", Kit::SettingKind::Toggle)]),
        Kit::SettingsTab.new("b", "通知", [row("y", Kit::SettingKind::Toggle)]),
      ]
      hits = [] of Kit::Hit
      Kit::SettingsPage.new.render(recording, hits, tabs, tab: "none")
      actions(hits).should contain "set:x:0"
      actions(hits).should_not contain "set:y:0"
    end

    it "入と切の行は、行のどこを押しても切り替わる" do
      hits = [] of Kit::Hit
      page = Kit::SettingsPage.new
      canvas = recording
      page.render(canvas, hits, one_tab([row("sound", Kit::SettingKind::Toggle, on: true)]))
      hit = hits.find!(&.action.==("set:sound:0"))
      hit.x.should eq page.style.area.x
      hit.w.should eq page.style.area.w
      hit.h.should eq page.style.row_h
      canvas.texts.should contain "ON"
    end

    it "入と切の文言は、渡した手続きから取る" do
      canvas = recording
      page = Kit::SettingsPage.new(toggle_label: ->(on : Bool) { on ? "入" : "切" })
      page.render(canvas, [] of Kit::Hit, one_tab([row("sound", Kit::SettingKind::Toggle)]))
      canvas.texts.should contain "切"
    end

    it "数値の行は、前後のボタンと、値を押して打つ場所を作る" do
      hits = [] of Kit::Hit
      canvas = recording
      Kit::SettingsPage.new.render(canvas, hits, one_tab([row("volume", Kit::SettingKind::Stepper, value: "5", edit: "5")]))
      actions(hits).should contain "set:volume:-1"
      actions(hits).should contain "set:volume:1"
      actions(hits).should contain "edit:volume"
      canvas.texts.should contain "−"
      canvas.texts.should contain "+"
    end

    it "候補の行は、向きの記号で描き、打つ場所を作らない" do
      hits = [] of Kit::Hit
      canvas = recording
      Kit::SettingsPage.new.render(canvas, hits, one_tab([row("mode", Kit::SettingKind::Choice, value: "自動")]))
      actions(hits).should eq ["tab:general", "set:mode:-1", "set:mode:1"]
      canvas.texts.should contain "<"
      canvas.texts.should contain ">"
    end

    it "文字の欄は、打てるときだけ押せる" do
      hits = [] of Kit::Hit
      page = Kit::SettingsPage.new
      page.render(recording, hits, one_tab([
        row("name", Kit::SettingKind::Text, value: "a", edit: "a"),
        row("fixed", Kit::SettingKind::Text, value: "b"),
      ]))
      actions(hits).count("edit:name").should eq 2
      actions(hits).should_not contain "edit:fixed"
    end

    it "上書きの行は、チェックと欄を別々に押せる" do
      hits = [] of Kit::Hit
      Kit::SettingsPage.new.render(recording, hits, one_tab([row("icon", Kit::SettingKind::Optional, on: true, value: "a", edit: "a")]))
      actions(hits).should contain "set:icon:0"
      actions(hits).should contain "edit:icon"
    end

    it "押せないボタンは、押せる場所を作らない" do
      hits = [] of Kit::Hit
      Kit::SettingsPage.new.render(recording, hits, one_tab([
        row("go", Kit::SettingKind::Button, on: true),
        row("stop", Kit::SettingKind::Button),
        row("tab:other", Kit::SettingKind::Button, on: true),
      ]))
      actions(hits).should eq ["tab:general", "set:go:0", "tab:other"]
    end

    it "下の帯のボタンを右から並べ、保存していない変更があるときだけ強調する" do
      theme = Kit::Theme.default
      buttons = [
        Kit::Setting.new("action.discard", "取り消す", Kit::SettingKind::Button, on: true),
        Kit::Setting.new("action.save", "保存", Kit::SettingKind::Button, value: "primary", on: true),
      ]
      page = Kit::SettingsPage.new
      {true, false}.each do |dirty|
        canvas = recording
        hits = [] of Kit::Hit
        page.render(canvas, hits, one_tab([] of Kit::Setting), Kit::SettingsBar.new("", dirty, buttons))
        save = hits.find!(&.action.==("set:action.save:0"))
        discard = hits.find!(&.action.==("set:action.discard:0"))
        (save.x + save.w).should eq page.style.area.right
        discard.x.should be < save.x
        save.y.should eq page.footer_top
        filled = canvas.calls.any? { |call| call.kind == :fill_rect && call.x == save.x && call.color == theme.roles.accent }
        filled.should eq dirty
      end
    end

    it "呼ぶ側の文は、帯の文より先に、注意の色で出す" do
      theme = Kit::Theme.default
      canvas = recording
      Kit::SettingsPage.new.render(
        canvas, [] of Kit::Hit, one_tab([] of Kit::Setting), Kit::SettingsBar.new("保存した"), notice: "保存していない")
      canvas.texts.should contain "保存していない"
      canvas.texts.should_not contain "保存した"
      canvas.calls.find!(&.text.==("保存していない")).color.should eq theme.roles.warn
    end
  end

  describe "枚に分ける" do
    many = Array.new(20) { |index| row("r#{index}", Kit::SettingKind::Toggle) }

    it "1 画面に収まらない行は枚に分け、枚を送るボタンを出す" do
      page = Kit::SettingsPage.new
      canvas = recording
      page.sheet_count(canvas, one_tab(many)).should eq 3
      hits = [] of Kit::Hit
      page.render(canvas, hits, one_tab(many), sheet: 1)
      actions(hits).should contain "scroll:0"
      actions(hits).should contain "scroll:2"
      canvas.texts.should contain "2 / 3"
      actions(hits).should contain "set:r8:0"
      actions(hits).should_not contain "set:r7:0"
    end

    it "端の枚では、その先へ送るボタンを押せなくする" do
      page = Kit::SettingsPage.new
      hits = [] of Kit::Hit
      page.render(recording, hits, one_tab(many), sheet: 99)
      actions(hits).select(&.starts_with?("scroll:")).should eq ["scroll:1"]
    end

    it "1 枚に収まるときは、枚を送るボタンを出さない" do
      hits = [] of Kit::Hit
      Kit::SettingsPage.new.render(recording, hits, one_tab(many.first(3)))
      actions(hits).any?(&.starts_with?("scroll:")).should be_false
    end

    it "見出しは、続く行と同じ枚へ置く" do
      settings = Array.new(8) { |index| row("r#{index}", Kit::SettingKind::Toggle) }
      settings << Kit::Setting.new("", "見出し", Kit::SettingKind::Heading)
      settings << row("after", Kit::SettingKind::Toggle)
      page = Kit::SettingsPage.new
      canvas = recording
      page.render(canvas, [] of Kit::Hit, one_tab(settings), sheet: 0)
      canvas.texts.should_not contain "見出し"
      canvas.texts.should contain "行 r7"
      following = recording
      page.render(following, [] of Kit::Hit, one_tab(settings), sheet: 1)
      following.texts.should eq ["全般", "見出し", "行 after", "OFF", "<", "2 / 2", ">"]
    end

    it "長い説明の文は、枚をまたいで全部出す" do
      text = Array.new(40) { |index| "説明 #{index}" }.join("\n")
      page = Kit::SettingsPage.new
      canvas = recording
      tabs = one_tab([Kit::Setting.new("", text, Kit::SettingKind::Note)])
      count = page.sheet_count(canvas, tabs)
      count.should be > 1
      shown = [] of String
      count.times do |index|
        sheet = recording
        page.render(sheet, [] of Kit::Hit, tabs, sheet: index)
        shown.concat(sheet.texts.select(&.starts_with?("説明")))
      end
      shown.size.should eq 40
    end
  end

  describe "中で送れる欄" do
    long = Array.new(60) { |index| "文 #{index}" }.join("\n")
    tabs = one_tab([Kit::Setting.new("", long, Kit::SettingKind::Document)])

    it "枚の残りの高さを使い、行の単位で出す" do
      page = Kit::SettingsPage.new
      canvas = recording
      page.render(canvas, [] of Kit::Hit, tabs)
      state = page.scroll_state.should_not be_nil
      state.first.should eq 0
      area = page.scroll_area.should_not be_nil
      (area.y + area.h).should eq page.content_bottom
      visible = canvas.texts.count(&.starts_with?("文"))
      state.last.should eq 60 - visible
    end

    it "送るボタンは、見えている行数より 1 行少なく送る" do
      page = Kit::SettingsPage.new
      canvas = recording
      hits = [] of Kit::Hit
      page.render(canvas, hits, tabs)
      visible = canvas.texts.count(&.starts_with?("文"))
      actions(hits).select(&.starts_with?("inner:")).should eq ["inner:#{visible - 1}"]
    end

    it "終わりを越えて頼まれたら、最後の位置で出す" do
      page = Kit::SettingsPage.new
      hits = [] of Kit::Hit
      page.render(recording, hits, tabs, inner: 999)
      state = page.scroll_state.should_not be_nil
      state.first.should eq state.last
      actions(hits).select(&.starts_with?("inner:")).size.should eq 1
    end

    it "つまみは、出している位置に合わせて溝の中を動く" do
      page = Kit::SettingsPage.new
      page.render(recording, [] of Kit::Hit, tabs)
      top = page.scroll_track.should_not be_nil
      top.thumb_y.should eq top.y
      page.render(recording, [] of Kit::Hit, tabs, inner: 999)
      bottom = page.scroll_track.should_not be_nil
      (bottom.thumb_y + bottom.thumb_h).should be_close(bottom.y + bottom.h, 1e-9)
    end

    it "欄に収まる文なら、送るボタンもつまみも出さない" do
      page = Kit::SettingsPage.new
      hits = [] of Kit::Hit
      page.render(recording, hits, one_tab([Kit::Setting.new("", "短い文", Kit::SettingKind::Document)]))
      actions(hits).any?(&.starts_with?("inner:")).should be_false
      page.scroll_track.should be_nil
      page.scroll_state.should eq Kit::ScrollState.new(0, 0)
    end

    it "欄の無い画面を描いたら、前の欄の様子を捨てる" do
      page = Kit::SettingsPage.new
      page.render(recording, [] of Kit::Hit, tabs)
      page.render(recording, [] of Kit::Hit, one_tab([row("x", Kit::SettingKind::Toggle)]))
      page.scroll_state.should be_nil
      page.scroll_area.should be_nil
      page.scroll_track.should be_nil
    end
  end

  it "テーマだけを渡したら、部品もそのテーマで描く" do
    default = Kit::Theme.default
    pink = Kit::Color.new(1.0, 0.0, 0.5, 1.0)
    theme = Kit::Theme.new(default.roles.copy_with(accent: pink), default.type, default.components)
    canvas = recording
    Kit::SettingsPage.new(theme: theme).render(canvas, [] of Kit::Hit, one_tab([row("x", Kit::SettingKind::Toggle)]))
    # 選んでいるタブは、部品が強調の色で塗る。
    canvas.calls.any? { |call| call.kind == :fill_rect && call.color == pink }.should be_true
    canvas.calls.any? { |call| call.color == default.roles.accent }.should be_false
  end

  it "部品だけを渡したら、画面が描く字も部品のテーマで描く" do
    widgets = Kit::Fluent.widgets
    page = Kit::SettingsPage.new(widgets)
    canvas = recording
    page.render(canvas, [] of Kit::Hit, one_tab([row("x", Kit::SettingKind::Toggle)]))
    canvas.calls.find!(&.text.==("行 x")).color.should eq widgets.theme.roles.text
    canvas.calls.any? { |call| call.color == Kit::Theme.default.roles.text }.should be_false
  end

  describe "Style" do
    it "渡した四角と寸法で並べる" do
      style = Kit::SettingsPage::Style.new(area: Kit::Rect.new(100.0, 50.0, 600.0, 400.0), row_h: 60.0, tab_h: 30.0, content_gap: 10.0)
      page = Kit::SettingsPage.new(style: style)
      hits = [] of Kit::Hit
      page.render(recording, hits, one_tab([row("x", Kit::SettingKind::Toggle)]))
      hits[0].y.should eq 50.0
      hits[0].h.should eq 30.0
      hit = hits.find!(&.action.==("set:x:0"))
      hit.x.should eq 100.0
      hit.y.should eq 90.0
      hit.w.should eq 600.0
      hit.h.should eq 60.0
      page.footer_top.should eq 450.0 - style.footer_h
    end
  end
end
