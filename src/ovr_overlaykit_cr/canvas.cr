# 描画先の抽象と、色と文字の揃えの型。
#
# 画面は CPU で描いた画素を IVROverlay へ渡す。ブラウザエンジンも GUI ツールキットも使わない。
# 実装は 2 つあり、OS で使い分ける。
# Linux では canvas/cairo.cr が libcairo を実行時に dlopen して描き、Windows では canvas/gdiplus.cr が GDI+ で描く。
require "./outline"

module OvrOverlaykit
  # 色。各成分は 0.0 から 1.0 で表す。
  record Color, r : Float64, g : Float64, b : Float64, a : Float64 = 1.0 do
    def self.hex(value : Int32, a : Float64 = 1.0) : Color
      new(((value >> 16) & 0xFF) / 255.0, ((value >> 8) & 0xFF) / 255.0, (value & 0xFF) / 255.0, a)
    end
  end

  # 文字の揃え。x をどこに合わせるか。
  enum Align
    Left
    Center
    Right
  end

  # 描画先の抽象。座標は左上を原点とした画素で、y は下へ増える。
  #
  # 画面を組み立てる側はこの抽象だけを使う。spec では、描いた内容を記録する RecordingCanvas へ差し替えられる。
  abstract class Canvas
    # 文字に使う書体の名前。同じ漢字でも、言語によって字形の違う書体（JP、SC、TC、KR）を選ぶ。
    property font_family : String = "Noto Sans CJK JP"

    abstract def width : Int32
    abstract def height : Int32

    # rgba が返す画素の数。座標より細かく描く実装では、width と height より大きい。
    def pixel_width : Int32
      width
    end

    def pixel_height : Int32
      height
    end

    # 全体を塗る。
    abstract def clear(color : Color) : Nil

    # 角を丸めた四角を塗る。
    abstract def fill_rect(x : Float64, y : Float64, w : Float64, h : Float64, color : Color, radius : Float64 = 0.0) : Nil

    # 角を丸めた四角の枠を描く。
    abstract def stroke_rect(x : Float64, y : Float64, w : Float64, h : Float64, color : Color, radius : Float64 = 0.0, line : Float64 = 2.0) : Nil

    # 線を描く。
    abstract def line(x1 : Float64, y1 : Float64, x2 : Float64, y2 : Float64, color : Color, width : Float64 = 2.0) : Nil

    # 円弧を描く。角度はラジアンで、0 が右、時計回りに増える。
    abstract def arc(cx : Float64, cy : Float64, radius : Float64, from : Float64, to : Float64, color : Color, width : Float64 = 2.0) : Nil

    # 文字を描く。y は文字の縦の中心である。
    abstract def text(x : Float64, y : Float64, text : String, size : Float64, color : Color, bold : Bool = false, align : Align = Align::Left) : Nil

    # 文字を描いたときの幅。折り返しに使う。
    abstract def text_width(text : String, size : Float64, bold : Bool = false) : Float64

    # 四角の中だけに描く。ブロックの中で描いたもののうち、四角からはみ出した部分は描かれない。
    # 枠からはみ出す内容を切り落とすときと、送れる領域で行の途中までを見せるときに使う。
    #
    # 入れ子にできる。内側では、外側の四角と重なる部分だけに描く。
    # ブロックを抜けると、例外で抜けたときも含めて、切り抜きは元へ戻る。
    # ブロックの中で clear は呼ばない。切り抜きに従うかが実装で揃わない。
    def clip(x : Float64, y : Float64, w : Float64, h : Float64, & : ->) : Nil
      push_clip(x, y, w, h)
      begin
        yield
      ensure
        pop_clip
      end
    end

    # 切り抜きを 1 段重ねる。clip から呼ぶ。pop_clip と対にして呼ぶこと。
    #
    # 既定では何もしない。切り抜きを持たない実装（アプリが spec のために書いた Canvas など）は、
    # 書き足さなくても動く。その実装では、はみ出した部分もそのまま描かれる。
    def push_clip(x : Float64, y : Float64, w : Float64, h : Float64) : Nil
    end

    # 切り抜きを 1 段戻す。
    def pop_clip : Nil
    end

    # 輪郭の中を塗る。アイコンのように、四角と円弧では描けない形に使う。
    #
    # 輪郭の座標を scale 倍し、(x, y) だけずらして描く。
    # 重なった図形は SVG の既定（nonzero）と同じ規則で塗り分け、向きが逆の図形を重ねたところは穴になる。
    #
    # 既定では何もしない。輪郭の塗りを持たない実装（アプリが spec のために書いた Canvas など）は、
    # 書き足さなくても動く。その実装では、形は描かれない。
    def fill_outline(outline : Outline, color : Color, x : Float64 = 0.0, y : Float64 = 0.0, scale : Float64 = 1.0) : Nil
    end

    # 角を丸めた四角の影を描く。枠を浮かせて見せるデザインシステムが、枠を塗る前に呼ぶ。
    #
    # 四角を (dx, dy) だけずらし、縁を blur の幅でぼかした形を、color で描く。
    # color の透けぐあいが、影のいちばん濃いところの濃さになる。
    #
    # 透ける色で、少しずつ大きさを変えた四角を重ねて描く。ぼかしの計算は持たないので、縁の濃さは段になる。
    # fill_rect だけを使うため、libcairo でも GDI+ でも同じ手順で描ける。
    def shadow_rect(
      x : Float64, y : Float64, w : Float64, h : Float64, color : Color,
      radius : Float64 = 0.0, blur : Float64 = 4.0, dx : Float64 = 0.0, dy : Float64 = 0.0,
    ) : Nil
      steps = blur.ceil.to_i.clamp(1, SHADOW_STEPS)
      # 重ねた結果の濃さが color の透けぐあいになるよう、1 枚の濃さを決める。
      alpha = 1.0 - (1.0 - color.a.clamp(0.0, 1.0)) ** (1.0 / steps)
      layer = Color.new(color.r, color.g, color.b, alpha)
      steps.times do |index|
        grow = blur * (steps - 1 - index) / steps
        fill_rect(x + dx - grow, y + dy - grow, w + grow * 2, h + grow * 2, layer, radius: radius + grow)
      end
    end

    # 影を描くときに重ねる四角の、最大の枚数。
    SHADOW_STEPS = 8

    # 描いた内容を、上の行から順に RGBA（1 画素 4 バイト、乗算済みでない値）で返す。IVROverlay が受け取る形である。
    abstract def rgba : Bytes
  end
end
