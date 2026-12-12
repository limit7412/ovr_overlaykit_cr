require "./layout"

module OvrOverlaykit
  # 塗る形の輪郭。直線と 3 次のベジェ曲線をつないだ図形の集まりである。
  #
  # アイコンのように、四角と円弧では描けない形を Canvas#fill_outline で塗るために使う。
  # 輪郭は自分の座標で持ち、描くときに位置と倍率を渡す。同じ輪郭を、大きさを変えて何度でも描ける。
  #
  # SVG の path 要素の d 属性は、parse で読める。SVG のファイルそのものは読まない。
  # 塗り分けの規則は SVG の既定（nonzero）と同じで、向きが逆の図形を重ねると穴になる。
  class Outline
    # 輪郭の 1 手。
    enum Kind
      # 新しい図形を始める。
      Move
      # 直線を引く。
      Line
      # 3 次のベジェ曲線を引く。(x1, y1) と (x2, y2) が制御点である。
      Curve
      # 図形を閉じる。
      Close
    end

    # 輪郭の 1 手。(x, y) は行き先で、制御点は Curve のときだけ使う。
    record Segment, kind : Kind, x : Float64 = 0.0, y : Float64 = 0.0,
      x1 : Float64 = 0.0, y1 : Float64 = 0.0, x2 : Float64 = 0.0, y2 : Float64 = 0.0

    # d 属性を読めなかった。
    class ParseError < ArgumentError
    end

    # 円弧 1 つを、ここまでの角度（ラジアン）ごとに曲線 1 本へ直す。
    ARC_STEP = Math::PI / 2

    getter segments = [] of Segment

    @x = 0.0
    @y = 0.0
    @start_x = 0.0
    @start_y = 0.0

    def empty? : Bool
      @segments.empty?
    end

    def move_to(x : Float64, y : Float64) : self
      @segments << Segment.new(Kind::Move, x, y)
      @x, @y = x, y
      @start_x, @start_y = x, y
      self
    end

    def line_to(x : Float64, y : Float64) : self
      @segments << Segment.new(Kind::Line, x, y)
      @x, @y = x, y
      self
    end

    # 3 次のベジェ曲線を引く。
    def curve_to(x1 : Float64, y1 : Float64, x2 : Float64, y2 : Float64, x : Float64, y : Float64) : self
      @segments << Segment.new(Kind::Curve, x, y, x1, y1, x2, y2)
      @x, @y = x, y
      self
    end

    # 2 次のベジェ曲線を引く。同じ形の 3 次の曲線に直して持つ。
    def quad_to(x1 : Float64, y1 : Float64, x : Float64, y : Float64) : self
      curve_to(
        @x + (x1 - @x) * 2 / 3, @y + (y1 - @y) * 2 / 3,
        x + (x1 - x) * 2 / 3, y + (y1 - y) * 2 / 3,
        x, y)
    end

    # 楕円の弧を引く。引数は SVG の A 命令と同じで、rotation は度である。曲線に直して持つ。
    def arc_to(rx : Float64, ry : Float64, rotation : Float64, large : Bool, sweep : Bool, x : Float64, y : Float64) : self
      return self if x == @x && y == @y

      rx = rx.abs
      ry = ry.abs
      return line_to(x, y) if rx == 0.0 || ry == 0.0

      # 端点の表し方から、中心の表し方へ直す（SVG の仕様の付録にある手順）。
      phi = rotation * Math::PI / 180
      cos = Math.cos(phi)
      sin = Math.sin(phi)
      dx = (@x - x) / 2
      dy = (@y - y) / 2
      px = cos * dx + sin * dy
      py = -sin * dx + cos * dy
      # 半径が端点の間に届かないときは、届くまで広げる。
      lambda = (px * px) / (rx * rx) + (py * py) / (ry * ry)
      if lambda > 1.0
        rx *= Math.sqrt(lambda)
        ry *= Math.sqrt(lambda)
      end
      numerator = rx * rx * ry * ry - rx * rx * py * py - ry * ry * px * px
      denominator = rx * rx * py * py + ry * ry * px * px
      factor = Math.sqrt(Math.max(numerator / denominator, 0.0))
      factor = -factor if large == sweep
      cxp = factor * rx * py / ry
      cyp = -factor * ry * px / rx
      cx = cos * cxp - sin * cyp + (@x + x) / 2
      cy = sin * cxp + cos * cyp + (@y + y) / 2
      from = Math.atan2((py - cyp) / ry, (px - cxp) / rx)
      delta = Math.atan2((-py - cyp) / ry, (-px - cxp) / rx) - from
      delta += Math::PI * 2 if sweep && delta < 0
      delta -= Math::PI * 2 if !sweep && delta > 0

      count = Math.max((delta.abs / ARC_STEP).ceil.to_i, 1)
      step = delta / count
      handle = 4.0 / 3.0 * Math.tan(step / 4)
      point = ->(angle : Float64) do
        ex = rx * Math.cos(angle)
        ey = ry * Math.sin(angle)
        {cx + cos * ex - sin * ey, cy + sin * ex + cos * ey}
      end
      tangent = ->(angle : Float64) do
        ex = -rx * Math.sin(angle)
        ey = ry * Math.cos(angle)
        {cos * ex - sin * ey, sin * ex + cos * ey}
      end
      count.times do |index|
        a = from + step * index
        b = a + step
        ax, ay = point.call(a)
        bx, by = point.call(b)
        tax, tay = tangent.call(a)
        tbx, tby = tangent.call(b)
        # 最後の 1 本は、計算の誤差が残らないよう、渡された端点で終える。
        bx, by = x, y if index == count - 1
        curve_to(ax + tax * handle, ay + tay * handle, bx - tbx * handle, by - tby * handle, bx, by)
      end
      self
    end

    # 図形を閉じる。次の手は、閉じた図形の始点から続く。
    def close : self
      @segments << Segment.new(Kind::Close)
      @x, @y = @start_x, @start_y
      self
    end

    # 輪郭を囲む四角。制御点も含めて囲むので、曲線の実際の範囲より少し広いことがある。空なら nil を返す。
    def bounds : Rect?
      xs = [] of Float64
      ys = [] of Float64
      @segments.each do |segment|
        next if segment.kind.close?
        xs << segment.x
        ys << segment.y
        next unless segment.kind.curve?
        xs << segment.x1 << segment.x2
        ys << segment.y1 << segment.y2
      end
      return nil if xs.empty?

      Rect.new(xs.min, ys.min, xs.max - xs.min, ys.max - ys.min)
    end

    # SVG の path 要素の d 属性を読む。
    #
    # 命令は M、L、H、V、C、S、Q、T、A、Z と、その小文字（相対の座標）を読める。
    # 読めない文字や、数の足りない命令があれば ParseError を投げる。
    def self.parse(data : String) : Outline
      Parser.new(data).parse
    end

    # d 属性を読む処理。
    private class Parser
      # 命令ごとの引数の数。
      ARITY = {'M' => 2, 'L' => 2, 'H' => 1, 'V' => 1, 'C' => 6, 'S' => 4, 'Q' => 4, 'T' => 2, 'A' => 7, 'Z' => 0}

      @chars : Array(Char)

      def initialize(data : String)
        @chars = data.chars
        @index = 0
        @outline = Outline.new
        @x = 0.0
        @y = 0.0
        @start_x = 0.0
        @start_y = 0.0
        # 直前の曲線の、終点の側の制御点。S と T が、これを折り返して使う。
        @cubic = nil.as({Float64, Float64}?)
        @quad = nil.as({Float64, Float64}?)
      end

      def parse : Outline
        command = nil.as(Char?)
        loop do
          skip
          break if @index >= @chars.size

          char = @chars[@index]
          if char.ascii_letter?
            raise ParseError.new("知らない命令: #{char}") unless ARITY.has_key?(char.upcase)
            command = char
            @index += 1
            if char.upcase == 'Z'
              run(char, [] of Float64)
              next
            end
          elsif command.nil? || command.upcase == 'Z'
            raise ParseError.new("命令の前に数がある（#{@index} 字目）")
          end

          current = command.not_nil!
          arguments = read_arguments(current)
          run(current, arguments)
          # M の後に続く数の組は、L として読む決まりである。
          command = current == 'M' ? 'L' : (current == 'm' ? 'l' : current)
        end
        @outline
      end

      private def run(command : Char, a : Array(Float64)) : Nil
        relative = command.ascii_lowercase?
        ox = relative ? @x : 0.0
        oy = relative ? @y : 0.0
        cubic = nil.as({Float64, Float64}?)
        quad = nil.as({Float64, Float64}?)
        case command.upcase
        when 'M'
          move(a[0] + ox, a[1] + oy)
        when 'L'
          line(a[0] + ox, a[1] + oy)
        when 'H'
          line(a[0] + ox, @y)
        when 'V'
          line(@x, a[0] + oy)
        when 'C'
          cubic = {a[2] + ox, a[3] + oy}
          @outline.curve_to(a[0] + ox, a[1] + oy, a[2] + ox, a[3] + oy, a[4] + ox, a[5] + oy)
          @x, @y = a[4] + ox, a[5] + oy
        when 'S'
          x1, y1 = reflect(@cubic)
          cubic = {a[0] + ox, a[1] + oy}
          @outline.curve_to(x1, y1, a[0] + ox, a[1] + oy, a[2] + ox, a[3] + oy)
          @x, @y = a[2] + ox, a[3] + oy
        when 'Q'
          quad = {a[0] + ox, a[1] + oy}
          @outline.quad_to(a[0] + ox, a[1] + oy, a[2] + ox, a[3] + oy)
          @x, @y = a[2] + ox, a[3] + oy
        when 'T'
          quad = reflect(@quad)
          @outline.quad_to(quad[0], quad[1], a[0] + ox, a[1] + oy)
          @x, @y = a[0] + ox, a[1] + oy
        when 'A'
          @outline.arc_to(a[0], a[1], a[2], a[3] != 0.0, a[4] != 0.0, a[5] + ox, a[6] + oy)
          # 端点が今の位置と同じ弧は、何も引かない決まりである。位置は変わらない。
          @x, @y = a[5] + ox, a[6] + oy
        when 'Z'
          @outline.close
          @x, @y = @start_x, @start_y
        end
        @cubic = cubic
        @quad = quad
      end

      private def move(x : Float64, y : Float64) : Nil
        @outline.move_to(x, y)
        @x, @y = x, y
        @start_x, @start_y = x, y
      end

      private def line(x : Float64, y : Float64) : Nil
        @outline.line_to(x, y)
        @x, @y = x, y
      end

      # 直前の制御点を、今の位置で折り返す。直前が同じ種類の曲線でなければ、今の位置を返す。
      private def reflect(control : {Float64, Float64}?) : {Float64, Float64}
        return {@x, @y} unless control

        {@x * 2 - control[0], @y * 2 - control[1]}
      end

      private def read_arguments(command : Char) : Array(Float64)
        count = ARITY[command.upcase]
        Array.new(count) do |position|
          skip
          # 弧の 2 つの旗は 0 か 1 の 1 字で、次の数と区切りなしに続くことがある。
          if command.upcase == 'A' && (position == 3 || position == 4)
            read_flag
          else
            read_number
          end
        end
      end

      private def read_flag : Float64
        char = @chars[@index]?
        raise ParseError.new("弧の旗が 0 でも 1 でもない（#{@index} 字目）") unless char == '0' || char == '1'
        @index += 1
        char == '1' ? 1.0 : 0.0
      end

      private def read_number : Float64
        start = @index
        @index += 1 if sign?(@chars[@index]?)
        digits = take_digits
        if @chars[@index]? == '.'
          @index += 1
          digits += take_digits
        end
        raise ParseError.new("数が足りない（#{start} 字目）") if digits == 0
        if (@chars[@index]? == 'e' || @chars[@index]? == 'E') && exponent?
          @index += 1
          @index += 1 if sign?(@chars[@index]?)
          take_digits
        end
        @chars[start...@index].join.to_f
      end

      private def sign?(char : Char?) : Bool
        char == '-' || char == '+'
      end

      private def take_digits : Int32
        count = 0
        while (char = @chars[@index]?) && char.ascii_number?
          @index += 1
          count += 1
        end
        count
      end

      # e の後に指数が続くか。続かなければ、e は数の一部ではない。
      private def exponent? : Bool
        following = @chars[@index + 1]?
        following = @chars[@index + 2]? if sign?(following)
        !following.nil? && following.ascii_number?
      end

      private def skip : Nil
        while (char = @chars[@index]?) && (char.ascii_whitespace? || char == ',')
          @index += 1
        end
      end
    end
  end
end
