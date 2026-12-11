require "../spec_helper"

# 呼ばれたことを記録するだけの OverlayRepository。
private class FakeTabRepository < OvrOverlaykit::OverlayRepository
  property? running : Bool = true
  property? creatable : Bool = true
  property? shown : Bool = false
  property? quitting : Bool = false
  getter opens = 0
  getter closes = 0
  getter created = [] of UInt64
  getter destroyed = [] of UInt64
  @opened = false

  def open : Bool
    @opens += 1
    @opened = running?
  end

  def opened? : Bool
    @opened && running?
  end

  def close : Nil
    @closes += 1
    @opened = false
  end

  # 接続が入れ替わったことにする。開き直せば、すぐにつながる。
  def drop : Nil
    @opened = false
  end

  def create_dashboard(key : String, name : String, width_m : Float32) : UInt64?
    return nil unless creatable?
    handle = (@created.size + 1).to_u64
    @created << handle
    handle
  end

  def destroy(handle : UInt64) : Nil
    @destroyed << handle
  end

  def set_raw(handle : UInt64, pixels : Bytes, width : Int32, height : Int32) : Bool
    true
  end

  def set_thumbnail(pixels : Bytes, width : Int32, height : Int32) : Bool
    true
  end

  def enable_pointer(handle : UInt64, width : Int32, height : Int32) : Bool
    true
  end

  def input(handle : UInt64, height : Int32) : OvrOverlaykit::Input
    OvrOverlaykit::Input.new([] of OvrOverlaykit::Click)
  end

  def show_keyboard(handle : UInt64, description : String, text : String, multiline : Bool) : Bool
    false
  end

  def visible?(handle : UInt64) : Bool
    shown?
  end

  def quit_requested? : Bool
    quitting?
  end
end

private def new_tab(repository, delays = [] of Time::Span)
  OvrOverlaykit::DashboardTab.new(repository, "spec.dashboard", "Spec", 2.4_f32, recreate_delays: delays)
end

describe OvrOverlaykit::DashboardTab do
  it "つながったらタブを作り、作った直後に on_create を呼ぶ" do
    repository = FakeTabRepository.new
    tab = new_tab(repository)
    seen = [] of UInt64
    tab.on_create = ->(handle : UInt64) { seen << handle; nil }

    tab.tick(Time.instant).should eq 1_u64
    tab.active?.should be_true
    seen.should eq [1_u64]
  end

  it "SteamVR が動いていない間は、間隔を空けて開き直す" do
    repository = FakeTabRepository.new
    repository.running = false
    tab = new_tab(repository)
    now = Time.instant

    tab.tick(now).should be_nil
    tab.tick(now + 29.seconds).should be_nil
    repository.opens.should eq 1

    repository.running = true
    tab.tick(now + 30.seconds).should eq 1_u64
    repository.opens.should eq 2
  end

  it "接続が切れたらタブを忘れ、つながり直したら作り直す" do
    repository = FakeTabRepository.new
    tab = new_tab(repository)
    lost = 0
    tab.on_lose = -> { lost += 1; nil }
    now = Time.instant
    tab.tick(now)

    repository.running = false
    tab.tick(now + 1.second).should be_nil
    tab.active?.should be_false
    lost.should eq 1
    # もう無いタブを消すようには頼まない。
    repository.destroyed.should be_empty

    repository.running = true
    tab.tick(now + 31.seconds).should eq 2_u64
  end

  it "接続が入れ替わっただけなら、間隔を待たずに作り直す" do
    repository = FakeTabRepository.new
    tab = new_tab(repository)
    now = Time.instant
    tab.tick(now)

    repository.drop
    tab.tick(now + 1.second).should eq 2_u64
  end

  it "SteamVR が終了しようとしていたら、タブを消して閉じ、間隔が過ぎるまでつなぎ直さない" do
    repository = FakeTabRepository.new
    tab = new_tab(repository)
    now = Time.instant
    tab.tick(now)

    repository.quitting = true
    tab.tick(now + 1.second).should be_nil
    repository.destroyed.should eq [1_u64]
    repository.closes.should eq 1

    repository.quitting = false
    tab.tick(now + 30.seconds).should be_nil
    tab.tick(now + 31.seconds).should eq 2_u64
  end

  it "タブを作れなければ閉じて、間隔を空けて試し直す" do
    repository = FakeTabRepository.new
    repository.creatable = false
    tab = new_tab(repository)
    now = Time.instant

    tab.tick(now).should be_nil
    repository.closes.should eq 1
    tab.tick(now + 29.seconds).should be_nil
    repository.opens.should eq 1

    repository.creatable = true
    tab.tick(now + 30.seconds).should eq 1_u64
  end

  it "release のあとは、間隔を待たずにつなぎ直す" do
    repository = FakeTabRepository.new
    tab = new_tab(repository)
    now = Time.instant
    tab.tick(now)

    tab.release
    tab.active?.should be_false
    repository.destroyed.should eq [1_u64]
    tab.tick(now + 1.second).should eq 2_u64
  end

  it "release に時刻を渡すと、その時刻まではつなぎ直さない" do
    repository = FakeTabRepository.new
    tab = new_tab(repository)
    now = Time.instant
    tab.tick(now)

    tab.release(now + 10.seconds)
    tab.tick(now + 9.seconds).should be_nil
    tab.tick(now + 10.seconds).should eq 2_u64
  end

  describe "作り直し" do
    it "予定を渡さなければ作り直さない" do
      repository = FakeTabRepository.new
      tab = new_tab(repository)
      now = Time.instant
      tab.tick(now)

      tab.tick(now + 1.hour).should eq 1_u64
      repository.destroyed.should be_empty
    end

    it "見えないまま予定の時刻を過ぎたら消し、間を空けて作り直す" do
      repository = FakeTabRepository.new
      tab = new_tab(repository, [30.seconds, 60.seconds])
      lost = 0
      tab.on_lose = -> { lost += 1; nil }
      now = Time.instant
      tab.tick(now)

      tab.tick(now + 29.seconds).should eq 1_u64
      tab.tick(now + 30.seconds).should be_nil
      repository.destroyed.should eq [1_u64]
      lost.should eq 1
      tab.recreate_count.should eq 1
      # 接続は閉じない。
      repository.closes.should eq 0

      tab.tick(now + 34.seconds).should be_nil
      tab.tick(now + 35.seconds).should eq 2_u64

      # 2 回目は、作り直した時刻から 60 秒後である。
      tab.tick(now + 94.seconds).should eq 2_u64
      tab.tick(now + 95.seconds).should be_nil
      tab.tick(now + 100.seconds).should eq 3_u64

      # 予定を使い切ったら、もう作り直さない。
      tab.tick(now + 1.hour).should eq 3_u64
      repository.destroyed.should eq [1_u64, 2_u64]
    end

    it "1 度でも見えたら、残りの予定を取り消す" do
      repository = FakeTabRepository.new
      tab = new_tab(repository, [30.seconds, 60.seconds])
      now = Time.instant
      tab.tick(now)

      repository.shown = true
      tab.tick(now + 10.seconds).should eq 1_u64
      tab.visible?.should be_true
      repository.shown = false

      tab.tick(now + 1.hour).should eq 1_u64
      repository.destroyed.should be_empty
    end

    it "作った拍に見えていたら、予定を取り消す" do
      repository = FakeTabRepository.new
      repository.shown = true
      tab = new_tab(repository, [30.seconds])
      now = Time.instant
      tab.tick(now).should eq 1_u64
      tab.visible?.should be_true

      repository.shown = false
      tab.tick(now + 1.hour).should eq 1_u64
      repository.destroyed.should be_empty
    end

    it "つながり直したら、予定を最初から数え直す" do
      repository = FakeTabRepository.new
      tab = new_tab(repository, [30.seconds, 60.seconds])
      now = Time.instant
      tab.tick(now)
      tab.tick(now + 30.seconds)
      tab.tick(now + 35.seconds).should eq 2_u64

      repository.running = false
      tab.tick(now + 40.seconds)
      repository.running = true
      tab.tick(now + 70.seconds).should eq 3_u64
      tab.recreate_count.should eq 0

      tab.tick(now + 99.seconds).should eq 3_u64
      tab.tick(now + 100.seconds).should be_nil
    end
  end
end
