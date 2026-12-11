require "../spec_helper"

# Direct3D 11 は Windows にしか無い。Windows の CI で、実際にテクスチャを作って確かめる。
{% if flag?(:windows) %}
  describe OvrOverlaykit::D3D11Texture do
    # CI のランナーには GPU が無いことがある。読み書きの確認なので、ソフトウェア実装でもよい。
    drivers = [OvrOverlaykit::LibD3D11::DRIVER_TYPE_HARDWARE, OvrOverlaykit::LibD3D11::DRIVER_TYPE_WARP]

    it "載せた画素が、そのままテクスチャに入る" do
      texture = OvrOverlaykit::D3D11Texture.new(drivers)
      pixels = Bytes.new(8 * 4 * 4) { |index| (index * 7 % 256).to_u8 }

      resource = texture.upload(pixels, 8, 4)
      resource.should_not be_nil
      texture.read_back.should eq pixels
    end

    it "同じ大きさで載せ直す間は、同じテクスチャを書き換える" do
      texture = OvrOverlaykit::D3D11Texture.new(drivers)
      first = texture.upload(Bytes.new(8 * 4 * 4, 0x11_u8), 8, 4)
      updated = Bytes.new(8 * 4 * 4, 0x22_u8)
      second = texture.upload(updated, 8, 4)

      second.should eq first
      texture.read_back.should eq updated
    end

    it "ダッシュボードの画面の大きさでも載せられる" do
      texture = OvrOverlaykit::D3D11Texture.new(drivers)
      width = 2048
      height = 1280
      pixels = Bytes.new(width * height * 4) { |index| (index % 251).to_u8 }
      texture.upload(pixels, width, height).should_not be_nil
      texture.read_back.should eq pixels
    end

    it "大きさの合わない画素は載せない" do
      OvrOverlaykit::D3D11Texture.new(drivers).upload(Bytes.new(15), 2, 2).should be_nil
    end
  end
{% end %}
