require "../spec_helper"

module OvrOverlaykit
  # 行を作る小道具を外から呼べるようにした、spec 用の入れ物。
  class SpecForm < SettingsForm
    getter saved = 0
    property? immediate = false

    def build(&block : SpecForm ->) : SettingsTab
      clear_rows
      tab("t", "タブ") { block.call(self) }
    end

    def add_check(key)
      check(key, key)
    end

    def add_choice(key, items, shown = nil, enabled = true, on_change = nil)
      choice(key, key, items, shown, enabled, on_change)
    end

    def add_spin(key, min, max, step = 1)
      spin(key, key, min, max, step)
    end

    def add_spin_range(key, range)
      spin(key, key, range)
    end

    def add_slider(key)
      slider(key, key)
    end

    def add_entry(key, **options)
      entry(key, key, **options)
    end

    def add_button(key, enabled = true, &block : -> Nil)
      button(key, key, enabled, &block)
    end

    def add_text_rows
      heading("見出し")
      note("説明")
      document("長い文")
    end

    def checked(key)
      checked?(key)
    end

    def chosen(key, items)
      selected(key, items)
    end

    def number(key)
      number_value(key)
    end

    def string(key)
      text(key)
    end

    def done
      settle
    end

    private def touch : Nil
      super
      @saved += 1 if immediate?
    end
  end
end

private def form : OvrOverlaykit::SpecForm
  OvrOverlaykit::SpecForm.new
end

describe OvrOverlaykit::SettingsForm do
  it "チェックの行は、押すたびに入と切が替わる" do
    subject = form
    subject.build(&.add_check("a")).settings[0].on.should be_false
    subject.press("a", 0)
    subject.checked("a").should be_true
    subject.edited?.should be_true
    subject.build(&.add_check("a")).settings[0].on.should be_true
  end

  it "候補の行は、前後へ移り、端からは反対の端へ回る" do
    subject = form
    items = %w[x y z]
    subject.build(&.add_choice("m", items))
    subject.press("m", -1)
    subject.chosen("m", items).should eq "z"
    subject.press("m", 1)
    subject.press("m", 0)
    subject.chosen("m", items).should eq "y"
  end

  it "候補の文言を、渡した手続きで直す" do
    subject = form
    tab = subject.build(&.add_choice("m", %w[x y], ->(value : String) { "<#{value}>" }))
    tab.settings[0].value.should eq "<x>"
    tab.settings[0].kind.should eq OvrOverlaykit::SettingKind::Choice
  end

  it "押せない候補の行は、値だけを出し、押しても変わらない" do
    subject = form
    tab = subject.build(&.add_choice("m", %w[x y], nil, false))
    tab.settings[0].kind.should eq OvrOverlaykit::SettingKind::Text
    tab.settings[0].edit.should be_nil
    subject.press("m", 1)
    subject.edited?.should be_false
  end

  it "選んでいた値が候補から外れたら、画面にも先頭の候補を出す" do
    subject = form
    subject.build(&.add_choice("m", %w[x y]))
    subject.press("m", 1)
    tab = subject.build(&.add_choice("m", %w[x z]))
    tab.settings[0].value.should eq "x"
    subject.chosen("m", %w[x z]).should eq "x"
    subject.press("m", 1)
    subject.chosen("m", %w[x z]).should eq "z"
  end

  it "候補を替えたら、渡した手続きを呼ぶ" do
    subject = form
    called = 0
    subject.build(&.add_choice("m", %w[x y], nil, true, -> { called += 1; nil }))
    subject.press("m", 1)
    called.should eq 1
  end

  it "整数の行は、刻みで動き、範囲に収まる" do
    subject = form
    subject.build(&.add_spin("n", 0, 10, 4))
    3.times { subject.press("n", 1) }
    subject.number("n").should eq 10
    subject.press("n", -1)
    subject.number("n").should eq 6
  end

  it "値がまだ無い整数の行は、下限を出し、読み出す値も下限にする" do
    subject = form
    subject.build(&.add_spin("n", 3, 10)).settings[0].value.should eq "3"
    subject.number("n").should eq 3
    subject.edited?.should be_false
  end

  it "整数の行は、打った値を範囲に収めて受け取る" do
    subject = form
    subject.build(&.add_spin("n", 0, 10))
    subject.input("n", " 99 ")
    subject.number("n").should eq 10
    subject.message.should be_empty
  end

  it "整数として読めない値は受け取らず、文を出す" do
    subject = form
    subject.build(&.add_spin("n", 0, 10))
    subject.input("n", "abc")
    subject.number("n").should eq 0
    subject.edited?.should be_false
    subject.message.should contain "abc"
    # 次に押すと文は消える。
    subject.press("n", 1)
    subject.message.should be_empty
  end

  it "整数の行は、Int32 の端まで動かしても桁あふれしない" do
    subject = form
    subject.build(&.add_spin("n", Int32::MIN, Int32::MAX, 1000))
    subject.input("n", Int32::MAX.to_s)
    subject.press("n", 1)
    subject.number("n").should eq Int32::MAX
    subject.input("n", Int32::MIN.to_s)
    subject.press("n", -1)
    subject.number("n").should eq Int32::MIN
  end

  it "範囲で渡した整数の行は、終端を含まない範囲の終端を受け取らない" do
    subject = form
    subject.build do |built|
      built.add_spin_range("open", 0...10)
      built.add_spin_range("closed", 0..10)
    end
    subject.input("open", "10")
    subject.number("open").should eq 9
    subject.input("closed", "10")
    subject.number("closed").should eq 10
  end

  it "割合の行は、整数に収まらない大きさの値を打たれても、上限と下限へ収める" do
    subject = form
    subject.build(&.add_slider("v"))
    subject.input("v", "1e100")
    subject.number("v").should eq 100
    subject.input("v", "-100000000")
    subject.number("v").should eq 0
    subject.message.should be_empty
  end

  it "割合の行は、0.05 ずつ動き、打った値は 0.01 の刻みへ丸める" do
    subject = form
    subject.build(&.add_slider("v")).settings[0].value.should eq "0.00"
    subject.press("v", 1)
    subject.number("v").should eq 5
    subject.input("v", "0.333")
    subject.number("v").should eq 33
    subject.input("v", "7")
    subject.number("v").should eq 100
    subject.input("v", "nan")
    subject.number("v").should eq 100
    subject.message.should contain "nan"
  end

  it "文字の行は、打った文字をそのまま持つ" do
    subject = form
    subject.build(&.add_entry("s", multiline: true)).settings[0].multiline.should be_true
    subject.input("s", " a b ")
    subject.string("s").should eq " a b "
  end

  it "数値の欄は、数値として読めない文字を受け取らない。空は、許したときだけ受け取る" do
    subject = form
    subject.build do |built|
      built.add_entry("strict", numeric: true)
      built.add_entry("loose", numeric: true, blank: true)
    end
    subject.input("strict", "1.5")
    subject.string("strict").should eq "1.5"
    subject.input("strict", "")
    subject.string("strict").should eq "1.5"
    subject.input("loose", "2")
    subject.input("loose", " ")
    subject.string("loose").should eq " "
  end

  it "打てない文字の行は、キーボードを出さず、打たれても変わらない" do
    subject = form
    subject.build(&.add_entry("s", enabled: false)).settings[0].edit.should be_nil
    subject.input("s", "x")
    subject.string("s").should be_empty
  end

  it "ボタンは、押せるときだけ処理を呼ぶ" do
    subject = form
    pressed = [] of String
    subject.build do |built|
      built.add_button("go") { pressed << "go" }
      built.add_button("stop", false) { pressed << "stop" }
    end
    subject.press("go", 0)
    subject.press("stop", 0)
    subject.press("unknown", 0)
    pressed.should eq ["go"]
  end

  it "見出し、説明、中で送れる欄は、名前の無い行になる" do
    tab = form.build(&.add_text_rows)
    tab.settings.map(&.kind).should eq [
      OvrOverlaykit::SettingKind::Heading, OvrOverlaykit::SettingKind::Note, OvrOverlaykit::SettingKind::Document,
    ]
    tab.settings.all?(&.key.empty?).should be_true
  end

  it "組み立て直すと、前の行の処理は残らない" do
    subject = form
    subject.build(&.add_check("old"))
    subject.build(&.add_check("new"))
    subject.press("old", 0)
    subject.checked("old").should be_false
  end

  it "settle で、変更が無い状態へ戻る" do
    subject = form
    subject.build(&.add_check("a"))
    subject.press("a", 0)
    subject.done
    subject.edited?.should be_false
  end

  it "touch を上書きすれば、変えるたびに保存できる" do
    subject = form
    subject.immediate = true
    subject.build do |built|
      built.add_check("a")
      built.add_spin("n", 0, 10)
    end
    subject.press("a", 0)
    subject.press("n", 1)
    subject.input("n", "x")
    subject.saved.should eq 2
  end
end
