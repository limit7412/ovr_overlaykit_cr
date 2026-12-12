require "../spec_helper"

{% if flag?(:windows) %}
  # 画素 1 つを {R, G, B, A} で取り出す。
  private def gdiplus_pixel(pixels : Bytes, width : Int32, x : Int32, y : Int32) : {UInt8, UInt8, UInt8, UInt8}
    offset = (y * width + x) * 4
    {pixels[offset], pixels[offset + 1], pixels[offset + 2], pixels[offset + 3]}
  end

  describe OvrOverlaykit::GdiplusCanvas do
    it "塗った色を RGBA の並びで返す" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 32).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      canvas.fill_rect(8.0, 8.0, 16.0, 16.0, OvrOverlaykit::Color.hex(0xaabbcc))

      pixels = canvas.rgba
      pixels.size.should eq 64 * 32 * 4
      gdiplus_pixel(pixels, 64, 0, 0).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 16, 16).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      # 四角の外は背景のままである。整数の座標を画素の境目に置いているので、縁もにじまない。
      gdiplus_pixel(pixels, 64, 7, 16).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 8, 16).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
    end

    it "影は、四角の中でいちばん濃く、外へ向かって薄くなる" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 64).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0xffffff))
      canvas.shadow_rect(16.0, 16.0, 32.0, 32.0, OvrOverlaykit::Color.new(0.0, 0.0, 0.0, 0.5), blur: 8.0)

      pixels = canvas.rgba
      # 中は、白に半分の濃さの黒を重ねた色になる。
      gdiplus_pixel(pixels, 64, 32, 32)[0].should be_close(128, 3)
      edge = gdiplus_pixel(pixels, 64, 12, 32)[0]
      far = gdiplus_pixel(pixels, 64, 9, 32)[0]
      (edge > 128 && edge < far && far < 255).should be_true
      gdiplus_pixel(pixels, 64, 4, 32).should eq({0xff_u8, 0xff_u8, 0xff_u8, 0xff_u8})
    end

    it "切り抜いた四角の外には描かない" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 32).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      canvas.clip(16.0, 8.0, 16.0, 8.0) do
        canvas.fill_rect(0.0, 0.0, 64.0, 32.0, OvrOverlaykit::Color.hex(0xaabbcc))
      end

      pixels = canvas.rgba
      gdiplus_pixel(pixels, 64, 20, 12).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 15, 12).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 32, 12).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 20, 7).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 20, 16).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
    end

    it "切り抜きを抜けたあとは、全体に描ける" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 32).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      canvas.clip(16.0, 8.0, 16.0, 8.0) { }
      canvas.fill_rect(0.0, 0.0, 8.0, 8.0, OvrOverlaykit::Color.hex(0xaabbcc))

      gdiplus_pixel(canvas.rgba, 64, 4, 4).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
    end

    it "入れ子の切り抜きは、重なる部分だけに描く" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 32).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      canvas.clip(0.0, 0.0, 32.0, 32.0) do
        canvas.clip(16.0, 0.0, 32.0, 32.0) do
          canvas.fill_rect(0.0, 0.0, 64.0, 32.0, OvrOverlaykit::Color.hex(0xaabbcc))
        end
        # 内側を抜けると、外側の切り抜きへ戻る。
        canvas.fill_rect(0.0, 0.0, 64.0, 4.0, OvrOverlaykit::Color.hex(0x445566))
      end

      pixels = canvas.rgba
      gdiplus_pixel(pixels, 64, 24, 16).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 8, 16).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 40, 16).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 8, 2).should eq({0x44_u8, 0x55_u8, 0x66_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 40, 2).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
    end

    it "ブロックが例外で抜けても、切り抜きを戻す" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 32).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      expect_raises(Exception, "途中で失敗") do
        canvas.clip(16.0, 8.0, 16.0, 8.0) { raise "途中で失敗" }
      end
      canvas.fill_rect(0.0, 0.0, 8.0, 8.0, OvrOverlaykit::Color.hex(0xaabbcc))

      gdiplus_pixel(canvas.rgba, 64, 4, 4).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
    end

    it "倍率を付けても、切り抜きは座標の単位で効く" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 32, 2).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      canvas.clip(16.0, 8.0, 16.0, 8.0) do
        canvas.fill_rect(0.0, 0.0, 64.0, 32.0, OvrOverlaykit::Color.hex(0xaabbcc))
      end

      pixels = canvas.rgba
      gdiplus_pixel(pixels, 128, 40, 24).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      gdiplus_pixel(pixels, 128, 30, 24).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 128, 66, 24).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
    end

    it "透けた色で塗ると、前に描いた画素を消す" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(8, 8).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0xff0000))
      canvas.clear(OvrOverlaykit::Color.new(0.0, 0.0, 0.0, 0.0))
      gdiplus_pixel(canvas.rgba, 8, 4, 4)[3].should eq 0_u8
    end

    it "文字を描き、幅を測る" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(256, 64).not_nil!
      background = OvrOverlaykit::Color.hex(0x000000)
      canvas.clear(background)
      blank = canvas.rgba

      canvas.text(8.0, 32.0, "通知 ABC", 20.0, OvrOverlaykit::Color.hex(0xffffff))
      canvas.rgba.should_not eq blank

      short = canvas.text_width("通知", 20.0)
      long = canvas.text_width("通知 ABC", 20.0)
      short.should be > 20.0
      short.should be < 60.0
      long.should be > short
      canvas.text_width("", 20.0).should eq 0.0
    end

    it "右揃えの文字は、指定した位置より右へはみ出さない" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(256, 64).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x000000))
      canvas.text(128.0, 32.0, "バージョン 1.2.3", 16.0, OvrOverlaykit::Color.hex(0xffffff), align: OvrOverlaykit::Align::Right)

      pixels = canvas.rgba
      drawn = [] of Int32
      64.times do |y|
        256.times { |x| drawn << x unless gdiplus_pixel(pixels, 256, x, y)[0] == 0 }
      end
      drawn.should_not be_empty
      drawn.max.should be <= 129
      drawn.min.should be < 60
    end

    it "無い書体を指定しても、既定の書体で描く" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(256, 64).not_nil!
      canvas.font_family = "OvrOverlaykit No Such Font"
      canvas.text_width("ABC", 20.0).should be > 0.0
    end

    it "並べた書体を前から順に試す" do
      OvrOverlaykit::GdiplusCanvas.font_candidates("BIZ UDPGothic, Meiryo UI ,,Yu Gothic UI")
        .should eq ["BIZ UDPGothic", "Meiryo UI", "Yu Gothic UI"]

      only = OvrOverlaykit::GdiplusCanvas.create(256, 64).not_nil!
      only.font_family = "Segoe UI"
      listed = OvrOverlaykit::GdiplusCanvas.create(256, 64).not_nil!
      listed.font_family = "OvrOverlaykit No Such Font, Segoe UI"
      listed.text_width("Dashboard", 20.0).should eq only.text_width("Dashboard", 20.0)
    end

    it "倍率を付けると、同じ座標のまま画素を増やして描く" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 32, 2).not_nil!
      canvas.width.should eq 64
      canvas.height.should eq 32
      canvas.pixel_width.should eq 128
      canvas.pixel_height.should eq 64

      background = {0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8}
      filled = {0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8}
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      canvas.fill_rect(8.0, 8.0, 16.0, 16.0, OvrOverlaykit::Color.hex(0xaabbcc))
      pixels = canvas.rgba
      pixels.size.should eq 128 * 64 * 4
      gdiplus_pixel(pixels, 128, 15, 32).should eq background
      gdiplus_pixel(pixels, 128, 16, 32).should eq filled
      gdiplus_pixel(pixels, 128, 47, 32).should eq filled
      gdiplus_pixel(pixels, 128, 48, 32).should eq background

      # 線の太さも倍率に従う。太さ 4 の横線は、画素では 8 行ぶんになる。
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      canvas.line(0.0, 16.0, 64.0, 16.0, OvrOverlaykit::Color.hex(0xaabbcc), 4.0)
      pixels = canvas.rgba
      gdiplus_pixel(pixels, 128, 64, 27).should eq background
      gdiplus_pixel(pixels, 128, 64, 28).should eq filled
      gdiplus_pixel(pixels, 128, 64, 35).should eq filled
      gdiplus_pixel(pixels, 128, 64, 36).should eq background
    end

    it "倍率を付けても、文字の幅は座標の単位で測る" do
      plain = OvrOverlaykit::GdiplusCanvas.create(256, 64).not_nil!
      doubled = OvrOverlaykit::GdiplusCanvas.create(256, 64, 2).not_nil!
      width = plain.text_width("通知 ABC", 20.0)
      doubled.text_width("通知 ABC", 20.0).should be_close(width, width * 0.1)
    end

    it "タブのアイコンの枠を、角を透かして描く" do
      size = OvrOverlaykit::IconFrame::SIZE
      canvas = OvrOverlaykit::GdiplusCanvas.create(size, size).not_nil!
      OvrOverlaykit::IconFrame.render(canvas) do |glyph, side, _stroke|
        canvas.fill_rect(side * 0.4, side * 0.4, side * 0.2, side * 0.2, glyph)
      end

      pixels = canvas.rgba
      # 地は余白を空けて丸めてあり、外側は透ける。
      gdiplus_pixel(pixels, size, 0, 0)[3].should eq 0_u8
      gdiplus_pixel(pixels, size, size // 2, 2)[3].should eq 0_u8
      # 余白の内側は地の色、ブロックで描いたところは印の色である。
      gdiplus_pixel(pixels, size, size // 2, 14).should eq({0x1f_u8, 0x23_u8, 0x2b_u8, 0xff_u8})
      gdiplus_pixel(pixels, size, size // 2, size // 2).should eq({0x5a_u8, 0xa9_u8, 0xff_u8, 0xff_u8})
    end

    it "プレリリースのタブのアイコンは、地と印の色を入れ替えて描く" do
      size = OvrOverlaykit::IconFrame::SIZE
      canvas = OvrOverlaykit::GdiplusCanvas.create(size, size).not_nil!
      OvrOverlaykit::IconFrame.render(canvas, inverted: true) do |glyph, side, _stroke|
        canvas.fill_rect(side * 0.4, side * 0.4, side * 0.2, side * 0.2, glyph)
      end

      pixels = canvas.rgba
      gdiplus_pixel(pixels, size, 0, 0)[3].should eq 0_u8
      gdiplus_pixel(pixels, size, size // 2, 14).should eq({0x5a_u8, 0xa9_u8, 0xff_u8, 0xff_u8})
      gdiplus_pixel(pixels, size, size // 2, size // 2).should eq({0x1f_u8, 0x23_u8, 0x2b_u8, 0xff_u8})
    end

    it "輪郭の中を塗り、向きが逆の図形を重ねたところは穴にする" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 32).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      # 外の四角は時計回り、中の四角は反時計回りである。位置を (8, 4) ずらし、2 倍にして描く。
      path = OvrOverlaykit::Outline.parse("M0 0H12V12H0ZM4 4V8H8V4Z")
      canvas.fill_outline(path, OvrOverlaykit::Color.hex(0xaabbcc), 8.0, 4.0, 2.0)

      pixels = canvas.rgba
      gdiplus_pixel(pixels, 64, 12, 8).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 20, 16).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 30, 26).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 6, 8).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 34, 8).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
    end

    it "同じ向きの図形を重ねたところは、穴にしない" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 32).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      path = OvrOverlaykit::Outline.parse("M0 0H12V12H0ZM4 4H8V8H4Z")
      canvas.fill_outline(path, OvrOverlaykit::Color.hex(0xaabbcc), 8.0, 4.0, 2.0)

      gdiplus_pixel(canvas.rgba, 64, 20, 16).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
    end

    it "曲線の輪郭を塗る" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(64, 64).not_nil!
      canvas.clear(OvrOverlaykit::Color.hex(0x112233))
      # 半径 20 の円。中心は塗られ、角は塗られない。
      path = OvrOverlaykit::Outline.parse("M12 32A20 20 0 1 1 52 32A20 20 0 1 1 12 32Z")
      canvas.fill_outline(path, OvrOverlaykit::Color.hex(0xaabbcc))

      pixels = canvas.rgba
      gdiplus_pixel(pixels, 64, 32, 32).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 32, 14).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 45, 45).should eq({0xaa_u8, 0xbb_u8, 0xcc_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 14, 14).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
      gdiplus_pixel(pixels, 64, 50, 50).should eq({0x11_u8, 0x22_u8, 0x33_u8, 0xff_u8})
    end

    it "描いた画面を PNG へ書き出す" do
      canvas = OvrOverlaykit::GdiplusCanvas.create(256, 128).not_nil!
      canvas.clear(OvrOverlaykit::Theme.default.roles.background)
      canvas.text(16.0, 64.0, "通知 ABC", 20.0, OvrOverlaykit::Theme.default.roles.text)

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
