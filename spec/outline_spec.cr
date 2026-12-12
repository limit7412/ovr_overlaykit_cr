require "./spec_helper"

private alias Outline = OvrOverlaykit::Outline
private alias Kind = OvrOverlaykit::Outline::Kind

private def kinds(path : Outline) : Array(Kind)
  path.segments.map(&.kind)
end

private def ends(path : Outline) : Array({Float64, Float64})
  path.segments.reject(&.kind.close?).map { |segment| {segment.x, segment.y} }
end

describe OvrOverlaykit::Outline do
  describe ".parse" do
    it "絶対の座標の直線と、閉じる命令を読む" do
      path = Outline.parse("M1 2L3 4H5V6Z")
      kinds(path).should eq [Kind::Move, Kind::Line, Kind::Line, Kind::Line, Kind::Close]
      ends(path).should eq [{1.0, 2.0}, {3.0, 4.0}, {5.0, 4.0}, {5.0, 6.0}]
    end

    it "相対の座標は、今の位置から数える" do
      path = Outline.parse("m1 2l3 4h5v6z")
      ends(path).should eq [{1.0, 2.0}, {4.0, 6.0}, {9.0, 6.0}, {9.0, 12.0}]
    end

    it "M の後に続く数の組は、直線として読む" do
      kinds(Outline.parse("M0 0 10 0 10 10")).should eq [Kind::Move, Kind::Line, Kind::Line]
      ends(Outline.parse("m1 1 2 0 0 2")).should eq [{1.0, 1.0}, {3.0, 1.0}, {3.0, 3.0}]
    end

    it "閉じた後の相対の座標は、図形の始点から数える" do
      path = Outline.parse("M10 10h5v5zm1 1h1")
      ends(path).last(2).should eq [{11.0, 11.0}, {12.0, 11.0}]
    end

    it "区切りを省いた数を読む" do
      ends(Outline.parse("M1.5.5-2-3,4e1 5E-1L+6 .25")).should eq [{1.5, 0.5}, {-2.0, -3.0}, {40.0, 0.5}, {6.0, 0.25}]
    end

    it "3 次の曲線を、制御点と一緒に読む" do
      segment = Outline.parse("M0 0C1 2 3 4 5 6").segments[1]
      segment.kind.should eq Kind::Curve
      {segment.x1, segment.y1, segment.x2, segment.y2, segment.x, segment.y}.should eq({1.0, 2.0, 3.0, 4.0, 5.0, 6.0})
    end

    it "S は、直前の曲線の制御点を今の位置で折り返す" do
      segment = Outline.parse("M0 0C1 2 3 4 5 6S9 9 10 10").segments[2]
      {segment.x1, segment.y1}.should eq({7.0, 8.0})
      {segment.x2, segment.y2, segment.x, segment.y}.should eq({9.0, 9.0, 10.0, 10.0})
    end

    it "直前が曲線でない S は、今の位置を制御点にする" do
      segment = Outline.parse("M0 0L5 6S9 9 10 10").segments[2]
      {segment.x1, segment.y1}.should eq({5.0, 6.0})
    end

    it "2 次の曲線は、同じ形の 3 次の曲線に直す" do
      segment = Outline.parse("M0 0Q3 6 6 0").segments[1]
      segment.kind.should eq Kind::Curve
      {segment.x1, segment.y1, segment.x2, segment.y2}.should eq({2.0, 4.0, 4.0, 4.0})
      follow = Outline.parse("M0 0Q3 6 6 0T12 0").segments[2]
      # 折り返した制御点は (9, -6) である。
      {follow.x1, follow.y1, follow.x2, follow.y2}.should eq({8.0, -4.0, 10.0, -4.0})
    end

    it "弧は、円の上を通る曲線に直す" do
      # 半径 10 の半円を、(0, 0) から (20, 0) へ時計回りに引く。中心は (10, 0) である。
      path = Outline.parse("M0 0A10 10 0 0 1 20 0")
      path.segments.size.should eq 3
      middle = path.segments[1]
      middle.x.should be_close(10.0, 1e-9)
      middle.y.should be_close(-10.0, 1e-9)
      last = path.segments[2]
      {last.x, last.y}.should eq({20.0, 0.0})
      # 制御点は、円の接線の上にある。
      middle.x1.should be_close(0.0, 1e-9)
      middle.y2.should be_close(-10.0, 1e-9)
    end

    it "弧の旗は、区切りなしに続いていても読む" do
      spaced = Outline.parse("M0 0a10 10 0 0 1 20 0")
      packed = Outline.parse("M0 0a10 10 0 0120 0")
      packed.segments.should eq spaced.segments
    end

    it "半径が足りない弧は、届くまで広げる" do
      last = Outline.parse("M0 0A1 1 0 0 1 20 0").segments.last
      {last.x, last.y}.should eq({20.0, 0.0})
    end

    it "半径が 0 の弧は直線にし、端点が同じ弧は何も引かない" do
      kinds(Outline.parse("M0 0A0 5 0 0 1 20 0")).should eq [Kind::Move, Kind::Line]
      kinds(Outline.parse("M0 0A5 5 0 0 1 0 0")).should eq [Kind::Move]
    end

    it "読めない字、命令の前の数、足りない数は誤りにする" do
      expect_raises(Outline::ParseError) { Outline.parse("M0 0X1 1") }
      expect_raises(Outline::ParseError) { Outline.parse("1 2L3 4") }
      expect_raises(Outline::ParseError) { Outline.parse("M0 0L1") }
      expect_raises(Outline::ParseError) { Outline.parse("M0 0Z1 1") }
      expect_raises(Outline::ParseError) { Outline.parse("M0 0A5 5 0 2 1 9 9") }
    end

    it "空の文字列は、空の輪郭になる" do
      Outline.parse("  ").empty?.should be_true
    end
  end

  describe "#bounds" do
    it "制御点も含めて囲む" do
      bounds = Outline.new.move_to(1.0, 2.0).curve_to(0.0, 9.0, 8.0, -1.0, 5.0, 4.0).close.bounds.not_nil!
      {bounds.x, bounds.y, bounds.w, bounds.h}.should eq({0.0, -1.0, 8.0, 10.0})
    end

    it "空なら nil を返す" do
      Outline.new.bounds.should be_nil
    end
  end
end
