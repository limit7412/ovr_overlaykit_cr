require "./spec_helper"

describe OvrOverlaykit::Confirm do
  it "1 回目は確認待ちにし、同じ対象の 2 回目で通す" do
    confirm = OvrOverlaykit::Confirm.new
    now = Time.instant
    confirm.press("quit", now).should be_false
    confirm.armed.should eq "quit"
    confirm.armed?("quit").should be_true
    confirm.press("quit", now + 1.second).should be_true
    confirm.armed.should be_nil
  end

  it "別の対象を押すと、確認待ちがそちらへ移る" do
    confirm = OvrOverlaykit::Confirm.new
    now = Time.instant
    confirm.press("left", now)
    confirm.press("right", now + 1.second).should be_false
    confirm.armed?("left").should be_false
    confirm.armed?("right").should be_true
  end

  it "期限の後の 2 回目は、1 回目として扱う" do
    confirm = OvrOverlaykit::Confirm.new(2.seconds)
    now = Time.instant
    confirm.press("quit", now)
    confirm.press("quit", now + 2.seconds).should be_false
    confirm.armed.should eq "quit"
    # 期限は、押し直した時刻から数え直す。
    confirm.press("quit", now + 3.seconds).should be_true
  end

  it "移った確認待ちの期限は、移った時刻から数える" do
    confirm = OvrOverlaykit::Confirm.new(2.seconds)
    now = Time.instant
    confirm.press("left", now)
    confirm.press("right", now + 1.second)
    confirm.expire(now + 2.seconds).should be_false
    confirm.expire(now + 3.seconds).should be_true
  end

  describe "#expire" do
    it "期限を過ぎたら取り消して真を返し、それまでは何もしない" do
      confirm = OvrOverlaykit::Confirm.new(4.seconds)
      now = Time.instant
      confirm.expire(now).should be_false
      confirm.press("quit", now)
      confirm.expire(now + 3.seconds).should be_false
      confirm.armed.should eq "quit"
      confirm.expire(now + 4.seconds).should be_true
      confirm.armed.should be_nil
      confirm.expire(now + 5.seconds).should be_false
    end
  end

  describe "#clear" do
    it "確認待ちを解き、確認待ちだったかを返す" do
      confirm = OvrOverlaykit::Confirm.new
      confirm.clear.should be_false
      confirm.press("quit")
      confirm.clear.should be_true
      confirm.armed.should be_nil
    end
  end
end
