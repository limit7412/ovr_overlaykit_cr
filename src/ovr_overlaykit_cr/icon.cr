require "./canvas"
require "./outline"

module OvrOverlaykit
  # 1 色で塗るアイコン。正方形の枠（一辺 size）の中の輪郭で持つ。
  #
  # 輪郭は SVG の path 要素の d 属性で渡す。読むのは最初に描くときの 1 回だけである。
  # 取り込み済みのアイコンは FluentIcons にある。アプリが自分のアイコンを足すときも、同じ形で作れる。
  class Icon
    # 輪郭が前提にする枠の一辺。SVG の viewBox の大きさである。
    getter size : Float64

    # 輪郭。d 属性を読めなければ Outline::ParseError を投げる。
    getter outline : Outline { Outline.parse(@data) }

    def initialize(@size : Float64, @data : String)
    end

    # (x, y) を左上とする一辺 size の正方形へ描く。
    def draw(canvas : Canvas, x : Float64, y : Float64, size : Float64, color : Color) : Nil
      canvas.fill_outline(outline, color, x, y, size / @size)
    end

    # (cx, cy) を中心とする一辺 size の正方形へ描く。
    def draw_centered(canvas : Canvas, cx : Float64, cy : Float64, size : Float64, color : Color) : Nil
      draw(canvas, cx - size / 2, cy - size / 2, size, color)
    end
  end
end
