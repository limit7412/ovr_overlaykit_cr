require "./spec_helper"

describe OvrOverlaykit::LongPress do
  it "押したまま時間が過ぎたら、その拍に 1 回だけ対象を返す" do
    press = OvrOverlaykit::LongPress.new(600.milliseconds)
    now = Time.instant
    press.press("reset", 100.0, 100.0, now)
    press.tick(now + 599.milliseconds).should be_nil
    press.holding?.should be_true
    press.tick(now + 600.milliseconds).should eq "reset"
    press.fired?.should be_true
    press.holding?.should be_false
    press.tick(now + 700.milliseconds).should be_nil
  end

  it "長押しが通ったあとに離すと真を返し、通る前に離すと偽を返す" do
    press = OvrOverlaykit::LongPress.new(600.milliseconds)
    now = Time.instant
    press.press("reset", 0.0, 0.0, now)
    press.release.should be_false
    press.tick(now + 1.second).should be_nil

    press.press("reset", 0.0, 0.0, now)
    press.tick(now + 1.second)
    press.release.should be_true
    press.fired?.should be_false
    press.release.should be_false
  end

  it "手ぶれの範囲で動いても続け、それより動いたら取り消す" do
    press = OvrOverlaykit::LongPress.new(600.milliseconds, slop: 24.0)
    now = Time.instant
    press.press("reset", 100.0, 100.0, now)
    press.move(110.0, 110.0).should be_false
    press.holding?.should be_true
    press.move(100.0, 125.0).should be_true
    press.target.should be_nil
    press.tick(now + 1.second).should be_nil
    # 取り消したあとは、元の位置へ戻っても続きにならない。
    press.move(100.0, 100.0).should be_false
    press.tick(now + 2.seconds).should be_nil
  end

  it "長押しが通ったあとは、動いても通ったことを覚えている" do
    press = OvrOverlaykit::LongPress.new(600.milliseconds)
    now = Time.instant
    press.press("reset", 0.0, 0.0, now)
    press.tick(now + 1.second)
    press.move(500.0, 500.0).should be_false
    press.release.should be_true
  end

  it "タブの外へ出たら取り消す" do
    press = OvrOverlaykit::LongPress.new(600.milliseconds)
    now = Time.instant
    press.press("reset", 0.0, 0.0, now)
    press.leave
    press.tick(now + 1.second).should be_nil
    press.release.should be_false
  end

  it "押せる場所の外を押したら、何も始めない" do
    press = OvrOverlaykit::LongPress.new(600.milliseconds)
    now = Time.instant
    press.press(nil, 0.0, 0.0, now)
    press.holding?.should be_false
    press.tick(now + 1.second).should be_nil
  end

  it "押し直すと、時間を数え直す" do
    press = OvrOverlaykit::LongPress.new(600.milliseconds)
    now = Time.instant
    press.press("a", 0.0, 0.0, now)
    press.press("b", 0.0, 0.0, now + 500.milliseconds)
    press.tick(now + 700.milliseconds).should be_nil
    press.tick(now + 1100.milliseconds).should eq "b"
  end

  describe "#progress" do
    it "押している間の進み具合を返す" do
      press = OvrOverlaykit::LongPress.new(600.milliseconds)
      now = Time.instant
      press.progress(now).should eq 0.0
      press.press("reset", 0.0, 0.0, now)
      press.progress(now + 300.milliseconds).should be_close(0.5, 1e-9)
      press.progress(now + 2.seconds).should eq 1.0
      press.tick(now + 2.seconds)
      press.progress(now).should eq 1.0
      press.release
      press.progress(now + 3.seconds).should eq 0.0
    end
  end
end
