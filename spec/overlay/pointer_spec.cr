require "../spec_helper"

# SteamVR の代わりに呼ばれる関数。C の関数ポインタとして渡すので、値は外の変数に置く。
module FakePointerCalls
  class_property input_method = -1
  class_property scale = {0.0_f32, 0.0_f32}
  class_property events = [] of {UInt32, Float32, Float32}
  # キーボードに打ってある文字と、出すように頼まれたキーボード（説明、最初の文字、行の種類、フラグ）。
  class_property keyboard_text = ""
  class_property shown = [] of {String, String, Int32, UInt32}
  # 震わせるように頼まれた内容（長さ、回数、強さ）。
  class_property haptics = [] of {Float32, Float32, Float32}
  # 立てるように頼まれたフラグ（フラグ、入切）。
  class_property flags = [] of {Int32, Bool}

  def self.table : OvrOverlaykit::LibOpenVR::IVROverlayFnTable*
    table = Pointer(OvrOverlaykit::LibOpenVR::IVROverlayFnTable).malloc(1)
    table.value.set_overlay_input_method = ->(_handle : UInt64, method : Int32) do
      FakePointerCalls.input_method = method
      0
    end.pointer
    table.value.set_overlay_mouse_scale = ->(_handle : UInt64, scale : OvrOverlaykit::LibOpenVR::HmdVector2*) do
      FakePointerCalls.scale = {scale.value.v[0], scale.value.v[1]}
      0
    end.pointer
    table.value.set_overlay_flag = ->(_handle : UInt64, flag : Int32, enabled : Bool) do
      FakePointerCalls.flags << {flag, enabled}
      0
    end.pointer
    table.value.trigger_laser_mouse_haptic_vibration = ->(_handle : UInt64, seconds : Float32, frequency : Float32, amplitude : Float32) do
      FakePointerCalls.haptics << {seconds, frequency, amplitude}
      0
    end.pointer
    table.value.poll_next_overlay_event = ->(_handle : UInt64, event : Void*, size : UInt32) do
      queued = FakePointerCalls.events.shift?
      if queued
        bytes = Bytes.new(event.as(UInt8*), size)
        bytes.fill(0_u8)
        offset = OvrOverlaykit::OverlayPointer::DATA_OFFSET
        IO::ByteFormat::SystemEndian.encode(queued[0], bytes[0, 4])
        IO::ByteFormat::SystemEndian.encode(queued[1], bytes[offset, 4])
        IO::ByteFormat::SystemEndian.encode(queued[2], bytes[offset + 4, 4])
        true
      else
        false
      end
    end.pointer
    table.value.show_keyboard_for_overlay = ->(_handle : UInt64, _mode : Int32, line : Int32, flags : UInt32, description : UInt8*, _max : UInt32, text : UInt8*, _user : UInt64) do
      FakePointerCalls.shown << {String.new(description), String.new(text), line, flags}
      0
    end.pointer
    table.value.get_keyboard_text = ->(buffer : UInt8*, size : UInt32) do
      bytes = FakePointerCalls.keyboard_text.to_slice
      length = Math.min(bytes.size, size.to_i - 1)
      buffer.copy_from(bytes.to_unsafe, length)
      buffer[length] = 0_u8
      length.to_u32
    end.pointer
    table
  end
end

describe OvrOverlaykit::OverlayPointer do
  it "キーボードを、フラグを付けずに出す。改行を打てるかは行の種類で伝える" do
    FakePointerCalls.shown.clear
    table = FakePointerCalls.table
    OvrOverlaykit::OverlayPointer.show_keyboard(table, 7_u64, "ホスト名", "frame.local", false).should eq 0
    OvrOverlaykit::OverlayPointer.show_keyboard(table, 7_u64, "対象", "a\nb", true).should eq 0

    FakePointerCalls.shown.should eq [
      {"ホスト名", "frame.local", OvrOverlaykit::LibOpenVR::TEXT_INPUT_SINGLE_LINE, 0_u32},
      {"対象", "a\nb", OvrOverlaykit::LibOpenVR::TEXT_INPUT_MULTIPLE_LINES, 0_u32},
    ]
  end

  it "キーボードの完了が届いたら、打ってある文字を読む" do
    FakePointerCalls.events.clear
    FakePointerCalls.keyboard_text = "frame.local と日本語"
    FakePointerCalls.events << {1202_u32, 0.0_f32, 0.0_f32}
    FakePointerCalls.events << {1200_u32, 0.0_f32, 0.0_f32}

    input = OvrOverlaykit::OverlayPointer.input(FakePointerCalls.table, 7_u64, 640)
    input.typed.should eq "frame.local と日本語"
    input.keyboard_closed.should be_true
    input.clicks.should be_empty
  end

  it "完了を押さずに閉じたときは、文字を読まない" do
    FakePointerCalls.events.clear
    FakePointerCalls.events << {1200_u32, 0.0_f32, 0.0_f32}

    input = OvrOverlaykit::OverlayPointer.input(FakePointerCalls.table, 7_u64, 640)
    input.typed.should be_nil
    input.keyboard_closed.should be_true
  end

  it "借りた接続でも、同じ手順でキーボードを出す" do
    FakePointerCalls.shown.clear
    table = FakePointerCalls.table.as(Void*)
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { true }, -> { 1_i64 }, ->(_version : String) { table })
    overlay.show_keyboard(7_u64, "欄", "値", false).should be_false

    overlay.open
    overlay.show_keyboard(7_u64, "欄", "値", false).should be_true
    FakePointerCalls.shown.size.should eq 1
  end

  it "マウスの入力と、画素の大きさの座標を頼む" do
    error = OvrOverlaykit::OverlayPointer.enable(FakePointerCalls.table, 7_u64, 1024, 640)

    error.should eq 0
    FakePointerCalls.input_method.should eq OvrOverlaykit::LibOpenVR::OVERLAY_INPUT_METHOD_MOUSE
    FakePointerCalls.scale.should eq({1024.0_f32, 640.0_f32})
  end

  it "イベントを読み切り、押して離した位置だけを、左上を原点にして返す" do
    FakePointerCalls.events.clear
    FakePointerCalls.events << {300_u32, 1.0_f32, 2.0_f32}
    FakePointerCalls.events << {302_u32, 100.0_f32, 40.0_f32}
    FakePointerCalls.events << {301_u32, 3.0_f32, 4.0_f32}
    FakePointerCalls.events << {302_u32, 10.0_f32, 640.0_f32}

    input = OvrOverlaykit::OverlayPointer.input(FakePointerCalls.table, 7_u64, 640)
    input.typed.should be_nil
    input.keyboard_closed.should be_false
    input.clicks.should eq [OvrOverlaykit::Click.new(100.0, 600.0), OvrOverlaykit::Click.new(10.0, 0.0)]
    FakePointerCalls.events.should be_empty
  end

  it "アイコンの「閉じる」を出すフラグを立てる" do
    FakePointerCalls.flags.clear
    OvrOverlaykit::OverlayPointer.enable_close(FakePointerCalls.table, 7_u64).should eq 0
    FakePointerCalls.flags.should eq [{1 << 25, true}]
  end

  it "コントローラーを震わせる。強さは 1.0 までに収める" do
    FakePointerCalls.haptics.clear
    OvrOverlaykit::OverlayPointer.haptic(FakePointerCalls.table, 7_u64, 0.02, 150.0, 2.0).should eq 0
    FakePointerCalls.haptics.should eq [{0.02_f32, 150.0_f32, 1.0_f32}]
  end

  it "長さか回数か強さが 0 のとき、壊れた値のときは、震わせない" do
    FakePointerCalls.haptics.clear
    table = FakePointerCalls.table
    OvrOverlaykit::OverlayPointer.haptic(table, 7_u64, 0.0, 150.0, 0.5).should eq 0
    OvrOverlaykit::OverlayPointer.haptic(table, 7_u64, 0.02, -1.0, 0.5).should eq 0
    OvrOverlaykit::OverlayPointer.haptic(table, 7_u64, 0.02, 150.0, Float64::NAN).should eq 0
    OvrOverlaykit::OverlayPointer.haptic(table, 7_u64, Float64::INFINITY, 150.0, 0.5).should eq 0
    FakePointerCalls.haptics.should be_empty
  end

  it "借りた接続でも、つながっている間だけ震わせる" do
    FakePointerCalls.haptics.clear
    table = FakePointerCalls.table.as(Void*)
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { true }, -> { 1_i64 }, ->(_version : String) { table })
    overlay.haptic(7_u64).should be_false

    overlay.open
    overlay.haptic(7_u64).should be_true
    FakePointerCalls.haptics.should eq [{0.02_f32, 150.0_f32, 0.5_f32}]
  end

  it "アイコンの「閉じる」が押されたことを読む" do
    FakePointerCalls.events.clear
    FakePointerCalls.events << {534_u32, 0.0_f32, 0.0_f32}

    input = OvrOverlaykit::OverlayPointer.input(FakePointerCalls.table, 7_u64, 640)
    input.closed.should be_true
    input.keyboard_closed.should be_false
    input.clicks.should be_empty
  end

  it "タブが見えるようになったことを読む" do
    FakePointerCalls.events.clear
    FakePointerCalls.events << {500_u32, 0.0_f32, 0.0_f32}

    input = OvrOverlaykit::OverlayPointer.input(FakePointerCalls.table, 7_u64, 640)
    input.shown.should be_true
    input.closed.should be_false
    input.clicks.should be_empty
  end

  it "借りた接続でも、アイコンの「閉じる」を出すフラグを立てる" do
    FakePointerCalls.flags.clear
    table = FakePointerCalls.table.as(Void*)
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { true }, -> { 1_i64 }, ->(_version : String) { table })
    overlay.enable_close(7_u64).should be_false

    overlay.open
    overlay.enable_close(7_u64).should be_true
    FakePointerCalls.flags.should eq [{1 << 25, true}]
  end

  it "借りた接続でも、同じ手順で押された位置を読む" do
    FakePointerCalls.events.clear
    table = FakePointerCalls.table.as(Void*)
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { true }, -> { 1_i64 }, ->(_version : String) { table })
    overlay.enable_pointer(7_u64, 1024, 640).should be_false
    overlay.input(7_u64, 640).clicks.should be_empty

    overlay.open
    overlay.enable_pointer(7_u64, 1024, 640).should be_true
    FakePointerCalls.events << {302_u32, 5.0_f32, 5.0_f32}
    overlay.input(7_u64, 640).clicks.should eq [OvrOverlaykit::Click.new(5.0, 635.0)]
  end

  it "大きさの足りないイベントは読まない" do
    OvrOverlaykit::OverlayPointer.click(Bytes.new(8), 12, 640).should be_nil
  end
end

private def motion(kind : OvrOverlaykit::PointerKind, x : Float64 = 0.0, y : Float64 = 0.0) : OvrOverlaykit::PointerEvent
  OvrOverlaykit::PointerEvent.new(kind, x, y)
end

describe "レーザーの動きの受け取り" do
  it "引いた、動いた、離した、外へ出たを、起きた順に、左上を原点にして返す" do
    FakePointerCalls.events.clear
    FakePointerCalls.events << {301_u32, 100.0_f32, 40.0_f32}
    FakePointerCalls.events << {300_u32, 100.0_f32, 140.0_f32}
    FakePointerCalls.events << {302_u32, 100.0_f32, 240.0_f32}
    FakePointerCalls.events << {304_u32, 0.0_f32, 0.0_f32}
    FakePointerCalls.events << {303_u32, 1.0_f32, 1.0_f32}

    input = OvrOverlaykit::OverlayPointer.input(FakePointerCalls.table, 7_u64, 640)
    input.pointer.should eq [
      motion(:press, 100.0, 600.0),
      motion(:move, 100.0, 500.0),
      motion(:release, 100.0, 400.0),
      motion(:leave),
    ]
    input.clicks.should eq [OvrOverlaykit::Click.new(100.0, 400.0)]
  end

  it "壊れた位置は読まない" do
    FakePointerCalls.events.clear
    FakePointerCalls.events << {300_u32, 10.0_f32, Float32::NAN}
    FakePointerCalls.events << {302_u32, Float32::INFINITY, 10.0_f32}

    input = OvrOverlaykit::OverlayPointer.input(FakePointerCalls.table, 7_u64, 640)
    input.pointer.should be_empty
    input.clicks.should be_empty
  end

  it "動きを渡されなければ、押して離した位置を離した動きとして並べる" do
    input = OvrOverlaykit::Input.new([OvrOverlaykit::Click.new(1.0, 2.0)])
    input.pointer.should eq [motion(:release, 1.0, 2.0)]
  end
end

describe "スティックで送る操作の受け取り" do
  it "レーザーで押せるようにするときに、送るイベントも頼む" do
    FakePointerCalls.flags.clear
    OvrOverlaykit::OverlayPointer.enable(FakePointerCalls.table, 7_u64, 1024, 640).should eq 0
    FakePointerCalls.flags.should eq [{1 << 6, true}]
  end

  it "送るイベントの縦の量を足し合わせ、ほかの入力と一緒に返す" do
    FakePointerCalls.events.clear
    FakePointerCalls.events << {305_u32, 9.0_f32, -1.0_f32}
    FakePointerCalls.events << {302_u32, 10.0_f32, 20.0_f32}
    FakePointerCalls.events << {305_u32, 0.0_f32, -0.5_f32}
    FakePointerCalls.events << {305_u32, 0.0_f32, Float32::NAN}

    input = OvrOverlaykit::OverlayPointer.input(FakePointerCalls.table, 7_u64, 640)
    input.scroll.should eq -1.5
    input.clicks.should eq [OvrOverlaykit::Click.new(10.0, 620.0)]
  end
end
