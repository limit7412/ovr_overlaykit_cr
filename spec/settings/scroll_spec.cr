require "../spec_helper"

module OvrOverlaykit
  # 欄の様子を外から決められる、spec 用の Scrollable。
  class SpecScrollable
    include Scrollable

    property scroll_state : ScrollState?
    property scroll_area : ScrollArea?
    property scroll_track : ScrollTrack?

    # 100 行の文を 10 行ずつ出す欄。文は y=100 から 240 px、1 行 24 px。溝は x=900 から幅 48。
    def initialize(first = 0)
      @scroll_state = ScrollState.new(first, 90)
      @scroll_area = ScrollArea.new(0.0, 100.0, 880.0, 240.0, 24.0)
      @scroll_track = ScrollTrack.new(900.0, 150.0, 48.0, 140.0, 150.0, 30.0)
    end
  end
end

private def setup(first = 0) : {OvrOverlaykit::SpecScrollable, OvrOverlaykit::Scroller}
  target = OvrOverlaykit::SpecScrollable.new(first)
  scroller = OvrOverlaykit::Scroller.new(target)
  scroller.position = first
  {target, scroller}
end

describe OvrOverlaykit::Scroller do
  start = Time.instant

  describe "文を掴む" do
    it "上へ動かした分だけ、先の行を出す" do
      _, scroller = setup
      scroller.press(10.0, 300.0, start).should be_false
      scroller.grabbing?.should be_true
      scroller.move(252.0, start + 1.second).should be_true
      scroller.position.should eq 2
      scroller.move(250.0, start + 2.seconds).should be_false
    end

    it "1 行に満たない動きを重ねても、掴んだ位置から数えて送る" do
      _, scroller = setup
      scroller.press(10.0, 300.0, start)
      scroller.move(292.0, start + 1.second)
      scroller.move(284.0, start + 2.seconds)
      scroller.move(276.0, start + 3.seconds)
      scroller.position.should eq 1
    end

    it "欄の端より先へは送らない" do
      _, scroller = setup(88)
      scroller.press(10.0, 300.0, start)
      scroller.move(-900.0, start + 1.second)
      scroller.position.should eq 90
      scroller.move(9000.0, start + 2.seconds)
      scroller.position.should eq 0
    end

    it "欄の外で引いたら掴まず、離したことを nil で知らせる" do
      _, scroller = setup
      scroller.press(10.0, 50.0, start)
      scroller.grabbing?.should be_false
      scroller.release(50.0, start).should be_nil
    end

    it "掴んでいて離したら、動いたかを返す" do
      _, scroller = setup
      scroller.press(10.0, 300.0, start)
      scroller.release(300.0, start + 1.second).should be_false
      scroller.press(10.0, 300.0, start + 2.seconds)
      scroller.release(200.0, start + 5.seconds).should be_true
    end

    it "タブの外へ出たら手放す" do
      _, scroller = setup
      scroller.press(10.0, 300.0, start)
      scroller.leave
      scroller.move(100.0, start).should be_false
      scroller.position.should eq 0
    end

    it "掴んでいる間に欄が無くなったら手放す" do
      target, scroller = setup
      scroller.press(10.0, 300.0, start)
      target.scroll_state = nil
      scroller.move(100.0, start).should be_false
      scroller.grabbing?.should be_false
    end
  end

  describe "つまみを掴む" do
    it "下へ動かした分だけ、全体のうちの位置を進める" do
      _, scroller = setup
      # つまみ（150 から 180）の上から 10 px のところを掴む。
      scroller.press(910.0, 160.0, start).should be_false
      # 溝のうち、つまみが動ける長さは 110。半分まで動かす。
      scroller.move(215.0, start).should be_true
      scroller.position.should eq 45
      scroller.move(999.0, start)
      scroller.position.should eq 90
    end

    it "溝の、つまみの無いところを引いたら、つまみの中央をそこへ合わせる" do
      _, scroller = setup
      scroller.press(910.0, 275.0, start).should be_true
      # 中央が 275 なら上端は 260。溝の上端から 110 で、動ける長さの端である。
      scroller.position.should eq 90
    end

    it "離しても惰性は付かない" do
      _, scroller = setup
      scroller.press(910.0, 160.0, start)
      scroller.move(215.0, start + 10.milliseconds)
      scroller.release(250.0, start + 20.milliseconds)
      scroller.gliding?.should be_false
    end
  end

  describe "惰性" do
    it "動かしながら離すと、離したあとも進み、やがて止まる" do
      _, scroller = setup
      scroller.press(10.0, 300.0, start)
      scroller.move(280.0, start + 20.milliseconds)
      scroller.move(260.0, start + 40.milliseconds)
      scroller.release(240.0, start + 60.milliseconds)
      scroller.gliding?.should be_true
      released = scroller.position
      scroller.glide(start + 200.milliseconds).should be_true
      scroller.position.should be > released
      scroller.glide(start + 10.seconds)
      scroller.gliding?.should be_false
    end

    it "止めてから離すと、惰性は付かない" do
      _, scroller = setup
      scroller.press(10.0, 300.0, start)
      scroller.move(240.0, start + 20.milliseconds)
      scroller.move(240.0, start + 1.second)
      scroller.release(240.0, start + 1100.milliseconds)
      scroller.gliding?.should be_false
    end

    it "欄の端へ着いたら止まる" do
      _, scroller = setup(89)
      scroller.press(10.0, 300.0, start)
      scroller.move(295.0, start + 20.milliseconds)
      scroller.release(290.0, start + 30.milliseconds)
      scroller.glide(start + 1.second)
      scroller.position.should eq 90
      scroller.gliding?.should be_false
    end

    it "トリガーを引くと止まる" do
      _, scroller = setup
      scroller.press(10.0, 300.0, start)
      scroller.move(260.0, start + 20.milliseconds)
      scroller.release(240.0, start + 40.milliseconds)
      scroller.press(10.0, 50.0, start + 50.milliseconds)
      scroller.gliding?.should be_false
    end

    it "同じ時間が経てば、拍の刻みが違っても同じ位置になる" do
      positions = [[500.milliseconds], [100.milliseconds, 230.milliseconds, 500.milliseconds]].map do |steps|
        _, scroller = setup
        scroller.press(10.0, 300.0, start)
        scroller.move(280.0, start + 20.milliseconds)
        scroller.release(260.0, start + 40.milliseconds)
        steps.each { |step| scroller.glide(start + 40.milliseconds + step) }
        scroller.position
      end
      positions[0].should eq positions[1]
    end
  end

  describe "#scroll" do
    it "スティックの 1 刻みで 3 行送る。正は前へ戻る向きである" do
      _, scroller = setup(10)
      scroller.scroll(-1.0).should be_true
      scroller.position.should eq 13
      scroller.scroll(1.0)
      scroller.position.should eq 10
    end

    it "1 刻みに満たない量でも、1 行は動かす" do
      _, scroller = setup(10)
      scroller.scroll(-0.1)
      scroller.position.should eq 11
    end

    it "端では動かず、偽を返す" do
      _, scroller = setup
      scroller.scroll(1.0).should be_false
      scroller.scroll(0.0).should be_false
    end

    it "欄が無ければ何もしない" do
      target, scroller = setup
      target.scroll_state = nil
      scroller.scroll(-1.0).should be_false
    end
  end

  it "reset は先頭へ戻し、掴んでいるものと惰性も捨てる" do
    _, scroller = setup(10)
    scroller.press(10.0, 300.0, start)
    scroller.move(260.0, start + 20.milliseconds)
    scroller.release(240.0, start + 40.milliseconds)
    scroller.gliding?.should be_true
    scroller.reset
    scroller.gliding?.should be_false
    scroller.glide(start + 200.milliseconds).should be_false
    scroller.position.should eq 0

    scroller.press(10.0, 300.0, start + 1.second)
    scroller.reset
    scroller.grabbing?.should be_false
    scroller.move(100.0, start + 2.seconds).should be_false
    scroller.position.should eq 0
  end

  it "sync で、頼んだ位置を実際に出した位置へ合わせる" do
    target, scroller = setup
    scroller.position = 999
    target.scroll_state = OvrOverlaykit::ScrollState.new(90, 90)
    scroller.sync
    scroller.position.should eq 90
    target.scroll_state = nil
    scroller.sync
    scroller.position.should eq 0
  end
end
