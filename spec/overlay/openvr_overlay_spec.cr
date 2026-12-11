require "../spec_helper"

# libopenvr_api.so は Linux でしか読まない。Windows では dlopen が無く、ファイルごと読み込まない。
{% unless flag?(:windows) %}
  # SteamVR の偽物（spec/support/fake_openvr_api.c）を共有ライブラリにして、OpenVROverlay に読ませる。
  # 偽物の動きは、同じファイルを開いて名前から探した変数で切り替える。
  module FakeOpenVR
    alias LibOpenVR = OvrOverlaykit::LibOpenVR

    SOURCE = File.join(__DIR__, "..", "support", "fake_openvr_api.c")

    @@directory : String?
    @@library = Pointer(Void).null

    # 偽物の libopenvr_api.so の場所。最初に呼ばれたときに作る。
    def self.path : String
      File.join(directory, "libopenvr_api.so")
    end

    def self.reset : Nil
      {"fake_find_error", "fake_quit_pending", "fake_finds", "fake_destroys", "fake_acknowledges", "fake_shutdowns"}.each do |name|
        variable(name).value = 0
      end
    end

    def self.find_error=(error : Int32)
      variable("fake_find_error").value = error
    end

    def self.quit_pending=(pending : Bool)
      variable("fake_quit_pending").value = pending ? 1 : 0
    end

    def self.count(name : String) : Int32
      variable("fake_#{name}").value
    end

    def self.cleanup : Nil
      LibC.dlclose(@@library) unless @@library.null?
      @@library = Pointer(Void).null
      @@directory.try { |directory| FileUtils.rm_rf(directory) }
      @@directory = nil
    end

    private def self.variable(name : String) : Int32*
      if @@library.null?
        @@library = LibC.dlopen(path, LibC::RTLD_NOW | LibC::RTLD_LOCAL)
        raise "偽物の libopenvr_api.so を開けなかった" if @@library.null?
      end
      pointer = LibC.dlsym(@@library, name)
      raise "偽物の libopenvr_api.so に #{name} が無い" if pointer.null?
      pointer.as(Int32*)
    end

    private def self.directory : String
      @@directory ||= begin
        directory = File.tempname("ovr-overlaykit-fake-openvr")
        Dir.mkdir_p(directory)
        slot = sizeof(Void*)
        defines = {
          "SYSTEM_TABLE_SIZE"                   => sizeof(LibOpenVR::IVRSystemFnTable) // slot,
          "OVERLAY_TABLE_SIZE"                  => sizeof(LibOpenVR::IVROverlayFnTable) // slot,
          "SYSTEM_POLL_NEXT_EVENT"              => offsetof(LibOpenVR::IVRSystemFnTable, @poll_next_event) // slot,
          "SYSTEM_ACKNOWLEDGE_QUIT_EXITING"     => offsetof(LibOpenVR::IVRSystemFnTable, @acknowledge_quit_exiting) // slot,
          "OVERLAY_FIND_OVERLAY"                => offsetof(LibOpenVR::IVROverlayFnTable, @find_overlay) // slot,
          "OVERLAY_DESTROY_OVERLAY"             => offsetof(LibOpenVR::IVROverlayFnTable, @destroy_overlay) // slot,
          "OVERLAY_SET_OVERLAY_WIDTH_IN_METERS" => offsetof(LibOpenVR::IVROverlayFnTable, @set_overlay_width_in_meters) // slot,
          "OVERLAY_HIDE_OVERLAY"                => offsetof(LibOpenVR::IVROverlayFnTable, @hide_overlay) // slot,
          "OVERLAY_IS_OVERLAY_VISIBLE"          => offsetof(LibOpenVR::IVROverlayFnTable, @is_overlay_visible) // slot,
          "OVERLAY_CREATE_DASHBOARD_OVERLAY"    => offsetof(LibOpenVR::IVROverlayFnTable, @create_dashboard_overlay) // slot,
        }
        arguments = ["-shared", "-fPIC", "-o", File.join(directory, "libopenvr_api.so"), SOURCE]
        defines.each { |name, value| arguments << "-D#{name}=#{value}" }
        error = IO::Memory.new
        status = Process.run(ENV["CC"]? || "cc", arguments, error: error)
        raise "偽物の libopenvr_api.so を作れなかった: #{error}" unless status.success?
        directory
      end
    end
  end

  Spec.after_suite { FakeOpenVR.cleanup }

  # 偽物の SteamVR へつないで、タブを 1 つ作った OpenVROverlay。接続が生きているかは、呼ぶたびに確かめる。
  private def fake_connected_overlay(interval : Time::Span = Time::Span.zero) : OvrOverlaykit::OpenVROverlay
    FakeOpenVR.reset
    overlay = OvrOverlaykit::OpenVROverlay.new(FakeOpenVR.path, liveness_interval: interval)
    overlay.open.should be_true
    overlay.create_dashboard("spec.dashboard", "Spec", 2.4_f32).should eq 1_u64
    overlay
  end

  describe OvrOverlaykit::OpenVROverlay do
    it "タブがあり SteamVR が答えている間は、終了とは見なさない" do
      overlay = fake_connected_overlay
      overlay.quit_requested?.should be_false
      overlay.quit_requested?.should be_false
      FakeOpenVR.count("finds").should eq 2
      overlay.opened?.should be_true
      overlay.close
    end

    it "作ったタブを SteamVR が探せなくなったら、接続が切れたと見なす" do
      overlay = fake_connected_overlay
      overlay.quit_requested?.should be_false

      FakeOpenVR.find_error = 10
      overlay.quit_requested?.should be_true
      # 終了のイベントは受けていないので、SteamVR へは答えない。
      FakeOpenVR.count("acknowledges").should eq 0

      # 切れたと分かった後は、開き直すまで問い合わせずに真を返す。
      FakeOpenVR.find_error = 0
      overlay.quit_requested?.should be_true
      FakeOpenVR.count("finds").should eq 2
      overlay.close
    end

    it "切れた接続へは、タブを消すように頼まない。閉じて開き直せば元に戻る" do
      overlay = fake_connected_overlay
      FakeOpenVR.find_error = 10
      overlay.quit_requested?.should be_true

      overlay.destroy(1_u64)
      FakeOpenVR.count("destroys").should eq 0
      overlay.close
      FakeOpenVR.count("shutdowns").should eq 1
      overlay.opened?.should be_false

      FakeOpenVR.find_error = 0
      overlay.open.should be_true
      overlay.create_dashboard("spec.dashboard", "Spec", 2.4_f32).should eq 1_u64
      overlay.quit_requested?.should be_false
      overlay.destroy(1_u64)
      # タブとアイコンの 2 つを消す。
      FakeOpenVR.count("destroys").should eq 2
      overlay.close
    end

    it "タブを作っていない間は、接続を確かめない" do
      overlay = fake_connected_overlay
      overlay.destroy(1_u64)
      FakeOpenVR.find_error = 10
      overlay.quit_requested?.should be_false
      FakeOpenVR.count("finds").should eq 0
      overlay.close
    end

    it "接続を確かめるのは、間隔を空けてからにする" do
      overlay = fake_connected_overlay(1.second)
      now = Time.instant
      overlay.quit_requested?(now).should be_false
      overlay.quit_requested?(now + 500.milliseconds).should be_false
      FakeOpenVR.count("finds").should eq 1

      FakeOpenVR.find_error = 10
      overlay.quit_requested?(now + 900.milliseconds).should be_false
      overlay.quit_requested?(now + 1.second).should be_true
      FakeOpenVR.count("finds").should eq 2
      overlay.close
    end

    it "終了のイベントを受けたら、終了してよいと SteamVR へ答える" do
      overlay = fake_connected_overlay
      FakeOpenVR.quit_pending = true
      overlay.quit_requested?.should be_true
      FakeOpenVR.count("acknowledges").should eq 1
      overlay.close
    end

    it "DashboardTab は、SteamVR が黙って落ちてもタブを作り直す" do
      FakeOpenVR.reset
      overlay = OvrOverlaykit::OpenVROverlay.new(FakeOpenVR.path, liveness_interval: Time::Span.zero)
      tab = OvrOverlaykit::DashboardTab.new(overlay, "spec.dashboard", "Spec", 2.4_f32, retry_interval: 30.seconds)
      lost = 0
      tab.on_lose = -> { lost += 1; nil }
      now = Time.instant
      tab.tick(now).should eq 1_u64

      # SteamVR が、終了のイベントを出さずに落ちた。
      FakeOpenVR.find_error = 10
      tab.tick(now + 1.second).should be_nil
      lost.should eq 1
      overlay.opened?.should be_false
      FakeOpenVR.count("shutdowns").should eq 1

      # 起動し直された SteamVR へ、間隔を空けてつなぎ直す。
      FakeOpenVR.find_error = 0
      tab.tick(now + 2.seconds).should be_nil
      tab.tick(now + 31.seconds).should eq 1_u64
      tab.release
    end

    it "指定があればその場所だけを見る" do
      OvrOverlaykit::OpenVROverlay.library_candidates("/custom/libopenvr_api.so", {"HOME" => "/nonexistent"}).should eq(
        ["/custom/libopenvr_api.so"])
    end

    it "指定も登録も無ければ、SteamOS が SteamVR を置く場所を見る" do
      candidates = OvrOverlaykit::OpenVROverlay.library_candidates("", {"HOME" => "/nonexistent"})
      candidates.size.should eq 1
      candidates.first.should start_with("/opt/steamvr/bin/linux")
      candidates.first.should end_with("/libopenvr_api.so")
    end

    it "登録されたランタイムを、SteamOS の場所より先に見る" do
      home = File.tempname("ovr-overlaykit-home")
      begin
        Dir.mkdir_p(File.join(home, ".config", "openvr"))
        File.write(File.join(home, ".config", "openvr", "openvrpaths.vrpath"), %({"runtime": ["/games/SteamVR", "/opt/steamvr"]}))

        candidates = OvrOverlaykit::OpenVROverlay.library_candidates("", {"HOME" => home})
        candidates.size.should eq 2
        candidates[0].should start_with("/games/SteamVR/bin/linux")
        candidates[1].should start_with("/opt/steamvr/bin/linux")
      ensure
        FileUtils.rm_rf(home)
      end
    end

    it "SteamVR が入っていなければ開けない" do
      overlay = OvrOverlaykit::OpenVROverlay.new("/nonexistent/libopenvr_api.so")
      overlay.open.should be_false
      overlay.opened?.should be_false
    end
  end
{% end %}
