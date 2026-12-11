require "../spec_helper"

# libcairo は Linux でしか読まない。Windows では dlopen が無く、ファイルごと読み込まない。
{% unless flag?(:windows) %}
  # 画素 1 つを {R, G, B, A} で取り出す。
  private def cairo_pixel(pixels : Bytes, width : Int32, x : Int32, y : Int32) : {UInt8, UInt8, UInt8, UInt8}
    offset = (y * width + x) * 4
    {pixels[offset], pixels[offset + 1], pixels[offset + 2], pixels[offset + 3]}
  end

  # libcairo が入っていない環境では、描く spec を飛ばす。CI では入れてから動かす。
  private def cairo_canvas(width : Int32, height : Int32) : OvrOverlaykit::CairoCanvas
    OvrOverlaykit::CairoCanvas.create(width, height) || pending!("libcairo が入っていない")
  end

  describe OvrOverlaykit::CairoCanvas do
    it "塗った色を RGBA の並びで返す" do
      canvas = cairo_canvas(64, 32)
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      canvas.fill_rect(8.0, 8.0, 16.0, 16.0, OvrOverlaykit::Color.hex(0xaabbcc))

      pixels = canvas.rgba
      pixels.size.should eq 64 * 32 * 4
      cairo_pixel(pixels, 64, 0, 0).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      cairo_pixel(pixels, 64, 16, 16).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      cairo_pixel(pixels, 64, 7, 16).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      cairo_pixel(pixels, 64, 8, 16).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
    end

    it "透けた色で塗ると、前に描いた画素を消す" do
      canvas = cairo_canvas(8, 8)
      canvas.clear(OvrOverlaykit::Color.hex(0xff0000))
      canvas.clear(OvrOverlaykit::Color.new(0.0, 0.0, 0.0, 0.0))
      cairo_pixel(canvas.rgba, 8, 4, 4)[3].should eq 0_u8

      # 塗ったあとは、ふつうに重ねて描ける。
      canvas.fill_rect(0.0, 0.0, 8.0, 8.0, OvrOverlaykit::Color.hex(0x00ff00))
      cairo_pixel(canvas.rgba, 8, 4, 4).should eq({0x00_u8, 0xff_u8, 0x00_u8, 0xff_u8})
    end

    it "文字の幅を測る" do
      canvas = cairo_canvas(256, 64)
      short = canvas.text_width("AB", 20.0)
      long = canvas.text_width("ABCDEF", 20.0)
      short.should be > 0.0
      long.should be > short
    end

    it "タブのアイコンの枠を、角を透かして描く" do
      size = OvrOverlaykit::IconFrame::SIZE
      canvas = cairo_canvas(size, size)
      OvrOverlaykit::IconFrame.render(canvas) do |glyph, side, _stroke|
        canvas.fill_rect(side * 0.4, side * 0.4, side * 0.2, side * 0.2, glyph)
      end

      pixels = canvas.rgba
      cairo_pixel(pixels, size, 0, 0)[3].should eq 0_u8
      cairo_pixel(pixels, size, size // 2, 14).should eq({0x1f_u8, 0x23_u8, 0x2b_u8, 0xff_u8})
      cairo_pixel(pixels, size, size // 2, size // 2).should eq({0x5a_u8, 0xa9_u8, 0xff_u8, 0xff_u8})
    end

    it "描いた画面を PNG へ書き出す" do
      canvas = cairo_canvas(64, 32)
      canvas.clear(OvrOverlaykit::Theme.default.roles.background)

      path = File.tempname("ovr-overlaykit", ".png")
      begin
        canvas.write_png(path).should be_true
        File.open(path, &.read_string(4)).to_slice.should eq Bytes[0x89, 0x50, 0x4e, 0x47]
      ensure
        File.delete(path) if File.exists?(path)
      end
    end
  end
{% end %}
