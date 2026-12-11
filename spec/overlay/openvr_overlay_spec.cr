require "../spec_helper"

# libopenvr_api.so は Linux でしか読まない。Windows では dlopen が無く、ファイルごと読み込まない。
{% unless flag?(:windows) %}
  describe OvrOverlaykit::OpenVROverlay do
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
