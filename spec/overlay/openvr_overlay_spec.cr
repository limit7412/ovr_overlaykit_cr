require "../spec_helper"

# libopenvr_api.so は Linux でしか読まない。Windows では dlopen が無く、ファイルごと読み込まない。
{% unless flag?(:windows) %}
  describe OvrOverlaykit::OpenVROverlay do
    it "指定があればその場所だけを見る" do
      OvrOverlaykit::OpenVROverlay.library_candidates("/custom/libopenvr_api.so", {"HOME" => "/nonexistent"}).should eq(
        ["/custom/libopenvr_api.so"])
    end

    it "指定が無ければ Steam Frame の既定の場所を見る" do
      candidates = OvrOverlaykit::OpenVROverlay.library_candidates("", {"HOME" => "/nonexistent"})
      candidates.first.should start_with("/opt/steamvr/bin/linux")
      candidates.first.should end_with("/libopenvr_api.so")
    end

    it "SteamVR が入っていなければ開けない" do
      overlay = OvrOverlaykit::OpenVROverlay.new("/nonexistent/libopenvr_api.so")
      overlay.open.should be_false
      overlay.opened?.should be_false
    end
  end
{% end %}
