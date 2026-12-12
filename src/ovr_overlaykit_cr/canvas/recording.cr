require "../canvas"

module OvrOverlaykit
  # 描いた内容を記録するだけの Canvas。画素は作らない。
  #
  # 画面を組み立てるコードの spec で、何をどこへ描いたかを確かめるために使う。
  # libcairo も GDI+ も要らないので、どの OS の CI でも動く。
  # 文字の幅は、1 字を字の大きさの半分として数える。
  class RecordingCanvas < Canvas
    # 描画の呼び出し 1 つ。kind は呼んだメソッドの名前で、text は文字を描いたときだけ入る。
    record Call, kind : Symbol, x : Float64, y : Float64, w : Float64, h : Float64, color : Color, text : String = "", size : Float64 = 0.0

    getter calls = [] of Call
    getter width : Int32
    getter height : Int32

    def initialize(@width : Int32, @height : Int32)
    end

    # 描いた文字を、描いた順に返す。
    def texts : Array(String)
      @calls.select { |call| call.kind == :text }.map(&.text)
    end

    # 全体を塗るのは画面の描き始めなので、それまでの記録は捨てる。残るのは最後に描いた画面である。
    def clear(color : Color) : Nil
      @calls.clear
      @calls << Call.new(:clear, 0.0, 0.0, @width.to_f, @height.to_f, color)
    end

    def fill_rect(x : Float64, y : Float64, w : Float64, h : Float64, color : Color, radius : Float64 = 0.0) : Nil
      @calls << Call.new(:fill_rect, x, y, w, h, color)
    end

    def stroke_rect(x : Float64, y : Float64, w : Float64, h : Float64, color : Color, radius : Float64 = 0.0, line : Float64 = 2.0) : Nil
      @calls << Call.new(:stroke_rect, x, y, w, h, color)
    end

    def line(x1 : Float64, y1 : Float64, x2 : Float64, y2 : Float64, color : Color, width : Float64 = 2.0) : Nil
      @calls << Call.new(:line, x1, y1, x2 - x1, y2 - y1, color)
    end

    def arc(cx : Float64, cy : Float64, radius : Float64, from : Float64, to : Float64, color : Color, width : Float64 = 2.0) : Nil
      @calls << Call.new(:arc, cx - radius, cy - radius, radius * 2, radius * 2, color)
    end

    def text(x : Float64, y : Float64, text : String, size : Float64, color : Color, bold : Bool = false, align : Align = Align::Left) : Nil
      @calls << Call.new(:text, x, y, text_width(text, size, bold), size, color, text, size)
    end

    def text_width(text : String, size : Float64, bold : Bool = false) : Float64
      text.size * size / 2
    end

    # 切り抜きは :clip と :unclip で記録する。その間の呼び出しが、切り抜きの中で描いたものである。
    def push_clip(x : Float64, y : Float64, w : Float64, h : Float64) : Nil
      @calls << Call.new(:clip, x, y, w, h, Color.new(0.0, 0.0, 0.0, 0.0))
    end

    def pop_clip : Nil
      @calls << Call.new(:unclip, 0.0, 0.0, 0.0, 0.0, Color.new(0.0, 0.0, 0.0, 0.0))
    end

    # 輪郭の塗りは、描いた先での輪郭を囲む四角で記録する。空の輪郭は記録しない。
    def fill_outline(outline : Outline, color : Color, x : Float64 = 0.0, y : Float64 = 0.0, scale : Float64 = 1.0) : Nil
      bounds = outline.bounds
      return unless bounds

      @calls << Call.new(:fill_outline, x + bounds.x * scale, y + bounds.y * scale, bounds.w * scale, bounds.h * scale, color)
    end

    def rgba : Bytes
      Bytes.new(@width * @height * 4)
    end
  end
end
