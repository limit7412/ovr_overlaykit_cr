require "../spec_helper"

# SteamVR の代わりに呼ばれる関数。C の関数ポインタとして渡すので、数は外の変数で数える。
module FakeOverlayCalls
  class_property raw = 0
  class_property texture = 0
  class_property texture_error = 0
  class_property last_texture = Pointer(Void).null

  # 消すように頼まれたハンドル。
  class_property destroyed = [] of UInt64

  def self.reset : Nil
    @@raw = 0
    @@texture = 0
    @@texture_error = 0
    @@last_texture = Pointer(Void).null
  end

  # SetOverlayRaw と SetOverlayTexture だけを差し替えた FnTable。
  def self.table : Void*
    table = Pointer(OvrOverlaykit::LibOpenVR::IVROverlayFnTable).malloc(1)
    table.value.set_overlay_raw = ->(_handle : UInt64, _pixels : Void*, _width : UInt32, _height : UInt32, _depth : UInt32) do
      FakeOverlayCalls.raw += 1
      0
    end.pointer
    table.value.set_overlay_texture = ->(_handle : UInt64, texture : OvrOverlaykit::LibOpenVR::Texture*) do
      FakeOverlayCalls.texture += 1
      FakeOverlayCalls.last_texture = texture.value.handle
      FakeOverlayCalls.texture_error
    end.pointer
    table.value.create_dashboard_overlay = ->(_key : UInt8*, _name : UInt8*, main : UInt64*, thumbnail : UInt64*) do
      main.value = 7_u64
      thumbnail.value = 8_u64
      0
    end.pointer
    table.value.set_overlay_width_in_meters = ->(_handle : UInt64, _width : Float32) { 0 }.pointer
    table.value.hide_overlay = ->(_handle : UInt64) { 0 }.pointer
    table.value.destroy_overlay = ->(handle : UInt64) do
      FakeOverlayCalls.destroyed << handle
      0
    end.pointer
    table.as(Void*)
  end
end

private class FakeUploader < OvrOverlaykit::TextureUploader
  property? available : Bool = true
  getter uploads = 0

  def upload(pixels : Bytes, width : Int32, height : Int32) : Void*?
    @uploads += 1
    available? ? Pointer(Void).new(0x1234_u64) : nil
  end
end

private def texture_overlay(uploader : OvrOverlaykit::TextureUploader?)
  FakeOverlayCalls.reset
  table = FakeOverlayCalls.table
  overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { true }, -> { 1_i64 }, ->(_version : String) { table }, uploader)
  overlay.open
  overlay
end

describe OvrOverlaykit::SharedOpenVROverlay do
  describe "#destroy" do
    it "タブに続けて、アイコンも消す" do
      overlay = texture_overlay(nil)
      FakeOverlayCalls.destroyed.clear
      handle = overlay.create_dashboard("spec.dashboard", "Spec", 2.4_f32).not_nil!

      overlay.destroy(handle)
      FakeOverlayCalls.destroyed.should eq [7_u64, 8_u64]
    end

    it "タブを作っていなければ、渡されたハンドルだけを消す" do
      overlay = texture_overlay(nil)
      FakeOverlayCalls.destroyed.clear

      overlay.destroy(7_u64)
      FakeOverlayCalls.destroyed.should eq [7_u64]
    end
  end

  describe "#set_raw" do
    it "テクスチャを使えるなら、画素をテクスチャへ載せて渡す" do
      uploader = FakeUploader.new
      overlay = texture_overlay(uploader)

      overlay.set_raw(7_u64, Bytes.new(16), 2, 2).should be_true
      overlay.set_raw(7_u64, Bytes.new(16), 2, 2).should be_true
      uploader.uploads.should eq 2
      FakeOverlayCalls.texture.should eq 2
      FakeOverlayCalls.last_texture.address.should eq 0x1234
      FakeOverlayCalls.raw.should eq 0
    end

    it "テクスチャを用意できなければ、以後は画素をそのまま渡す" do
      uploader = FakeUploader.new
      uploader.available = false
      overlay = texture_overlay(uploader)

      overlay.set_raw(7_u64, Bytes.new(16), 2, 2).should be_true
      overlay.set_raw(7_u64, Bytes.new(16), 2, 2).should be_true
      uploader.uploads.should eq 1
      FakeOverlayCalls.texture.should eq 0
      FakeOverlayCalls.raw.should eq 2
    end

    it "SteamVR がテクスチャを受け取らなければ、以後は画素をそのまま渡す" do
      uploader = FakeUploader.new
      overlay = texture_overlay(uploader)
      FakeOverlayCalls.texture_error = 1

      overlay.set_raw(7_u64, Bytes.new(16), 2, 2).should be_true
      overlay.set_raw(7_u64, Bytes.new(16), 2, 2).should be_true
      FakeOverlayCalls.texture.should eq 1
      FakeOverlayCalls.raw.should eq 2
    end

    it "テクスチャの手段を渡されなければ、画素をそのまま渡す" do
      overlay = texture_overlay(nil)
      overlay.set_raw(7_u64, Bytes.new(16), 2, 2).should be_true
      FakeOverlayCalls.raw.should eq 1
    end

    it "大きさの合わない画素は渡さない" do
      overlay = texture_overlay(FakeUploader.new)
      overlay.set_raw(7_u64, Bytes.new(15), 2, 2).should be_false
      FakeOverlayCalls.texture.should eq 0
      FakeOverlayCalls.raw.should eq 0
    end
  end

  it "タブを作る前は、アイコンを渡さない" do
    overlay = texture_overlay(nil)
    overlay.set_thumbnail(Bytes.new(16), 2, 2).should be_false
    FakeOverlayCalls.raw.should eq 0
  end

  # 関数は呼ばないので、中身が空の FnTable で足りる。
  table = Pointer(OvrOverlaykit::LibOpenVR::IVROverlayFnTable).malloc(1).as(Void*)

  it "持ち主が初期化できていなければ開けない" do
    asked = [] of String
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { false }, -> { 0_i64 }, ->(version : String) { asked << version; table })
    overlay.open.should be_false
    overlay.opened?.should be_false
    asked.should be_empty
  end

  it "持ち主の接続から IVROverlay を受け取って開く" do
    asked = [] of String
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { true }, -> { 1_i64 }, ->(version : String) { asked << version; table })
    overlay.open.should be_true
    overlay.opened?.should be_true
    asked.should eq [OvrOverlaykit::SharedOpenVROverlay::IVROVERLAY_VERSION]
  end

  it "持ち主が初期化し直したら、受け取り直すまで閉じている扱いにする" do
    session = 1_i64
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { true }, -> { session }, ->(_version : String) { table })
    overlay.open.should be_true

    session = 2_i64
    overlay.opened?.should be_false
    overlay.open.should be_true
    overlay.opened?.should be_true
  end

  it "持ち主が閉じたら、閉じている扱いにする" do
    connected = true
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { connected }, -> { 1_i64 }, ->(_version : String) { table })
    overlay.open.should be_true

    connected = false
    overlay.opened?.should be_false
    overlay.set_raw(7_u64, Bytes.new(4), 1, 1).should be_false
  end

  it "SteamVR が版を持たなければ開かず、同じ接続では確かめ直さない" do
    asked = 0
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { true }, -> { 1_i64 }, ->(_version : String) { asked += 1; Pointer(Void).null })
    overlay.open.should be_false
    overlay.open.should be_false
    asked.should eq 1
  end

  it "終了のイベントは読まない" do
    overlay = OvrOverlaykit::SharedOpenVROverlay.new(-> { true }, -> { 1_i64 }, ->(_version : String) { table })
    overlay.open
    overlay.quit_requested?.should be_false
  end
end
