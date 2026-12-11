require "./canvas"

module OvrOverlaykit
  # 文字列を、決まった幅の枠へ収める処理。
  #
  # 訳した言語では、日本語に合わせて決めた枠を文字列が超えやすい。
  # 枠をはみ出すと隣の部品に重なり、押せる場所と見た目がずれる。
  module Text
    # 長い文字列を枠へ収めるとき、ここまでは字を小さくする。それでも収まらなければ末尾を「…」で切る。
    MIN_FIT_RATIO = 0.72
    # 字を小さくするときに、枠の幅に対して残す余裕。
    # 幅ちょうどを狙うと、小さくした字の幅が比例からわずかに外れて収まらず、収まるはずの文字列まで切られる。
    FIT_MARGIN = 0.97
    # 幅へ収めるときに測る字数の上限。枠に入るのは、これよりずっと少ない。
    MAX_FIT_CHARS = 512
    # 折り返しで、最初に試す 1 行の字数。
    WRAP_PROBE = 32

    # 文字列を幅へ収める。まず字を小さくし、それでも収まらなければ末尾を「…」で切る。
    # 描く文字列と、描く字の大きさを返す。
    #
    # 外から届いた文字列は、長さに上限が無い。1 字ずつ削って測り直すと、長い文字列で描画が主ループを長く止める。
    # そのため、MAX_FIT_CHARS 字を超える分は測らずに捨て、残りは二分探索で切る位置を決める。
    #
    # margin は、字を小さくするときに枠の幅に対して残す余裕である。1.0 を渡すと、幅ちょうどを狙う。
    def self.fit(
      canvas : Canvas, text : String, size : Float64, width : Float64, bold : Bool = false,
      margin : Float64 = FIT_MARGIN,
    ) : {String, Float64}
      shrunk = size * MIN_FIT_RATIO
      if text.size <= MAX_FIT_CHARS
        measured = canvas.text_width(text, size, bold)
        return {text, size} if measured <= width

        shrunk = Math.max(size * width / measured * margin, shrunk)
        return {text, shrunk} if canvas.text_width(text, shrunk, bold) <= width
      end

      chars = text.chars.first(MAX_FIT_CHARS)
      low = 0
      high = chars.size
      while low < high
        middle = (low + high + 1) // 2
        if canvas.text_width("#{chars.first(middle).join}…", shrunk, bold) <= width
          low = middle
        else
          high = middle - 1
        end
      end
      return {"#{chars.first(low).join}…", shrunk} if low > 0
      {"…", shrunk}
    end

    # 幅へ収めて描く。収め方は fit と同じである。
    def self.draw_fitted(
      canvas : Canvas, x : Float64, y : Float64, text : String, size : Float64, color : Color, width : Float64,
      bold : Bool = false, align : Align = Align::Left,
    ) : Nil
      fitted, fitted_size = fit(canvas, text, size, width, bold)
      canvas.text(x, y, fitted, fitted_size, color, bold: bold, align: align)
    end

    # 文を幅に収まる行へ折り返す。改行があれば、そこでも分ける。
    #
    # 字の単位で折る。日本語は語の区切りに空白が無く、英語も 1 行が短いので、語の途中で折れても読める。
    # bold には、描くときと同じ太さを渡す。太字は英字の幅が広く、通常の太さで測ると右端からはみ出す。
    def self.wrap(canvas : Canvas, text : String, size : Float64, width : Float64, bold : Bool = false) : Array(String)
      lines = [] of String
      text.each_line do |paragraph|
        chars = paragraph.chars
        if chars.empty?
          lines << ""
          next
        end
        start = 0
        while start < chars.size
          count = wrap_count(canvas, chars, start, size, width, bold)
          lines << chars[start, count].join
          start += count
        end
      end
      lines
    end

    # chars の start から、幅に収まる最も長い字数を返す。1 字も収まらなくても 1 を返す。
    #
    # 測るのは 1 行に入る程度の字数だけにする。残りの全文を上限に探すと、改行の無い長い本文で、
    # 行ごとに全文を測り直すことになり、長さの二乗の時間がかかる。
    # 収まる間は試す字数を倍にし、収まらなくなったところで、その間を二分探索する。
    private def self.wrap_count(canvas : Canvas, chars : Array(Char), start : Int32, size : Float64, width : Float64, bold : Bool) : Int32
      remaining = chars.size - start
      fits = ->(count : Int32) { canvas.text_width(chars[start, count].join, size, bold) <= width }

      low = 1
      high = Math.min(WRAP_PROBE, remaining)
      while fits.call(high)
        return remaining if high == remaining
        low = high
        high = Math.min(high * 2, remaining)
      end

      # low は収まる（1 は収まるものとして扱う）。high は収まらない。
      while high - low > 1
        middle = (low + high) // 2
        if fits.call(middle)
          low = middle
        else
          high = middle
        end
      end
      low
    end
  end
end
