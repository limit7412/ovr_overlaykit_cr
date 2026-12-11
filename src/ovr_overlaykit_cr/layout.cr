require "./hit"

module OvrOverlaykit
  # 画面の中の四角。左上を原点とした画素で表す。
  #
  # 配置（Layout）が返し、部品（Widgets）と押せる場所（Hit）へ渡す。
  # 部品のメソッドは x、y、w、h を並べて受け取るので、`*rect.xywh` と書いて渡す。
  #
  # ```
  # left, right = OvrOverlaykit::Layout.row(area, [OvrOverlaykit::Layout.flex, OvrOverlaykit::Layout.fixed(160.0)], gap: 16.0)
  # widgets.button(canvas, *right.xywh, "保存")
  # hits << right.hit("save")
  # ```
  record Rect, x : Float64, y : Float64, w : Float64, h : Float64 do
    def right : Float64
      x + w
    end

    def bottom : Float64
      y + h
    end

    def center_x : Float64
      x + w / 2
    end

    def center_y : Float64
      y + h / 2
    end

    # x、y、w、h の組。部品のメソッドへ `*rect.xywh` で渡す。
    def xywh : {Float64, Float64, Float64, Float64}
      {x, y, w, h}
    end

    # 四辺を内側へ寄せる。寄せすぎて幅や高さが負になるときは 0 にし、位置は中央に置く。
    def inset(horizontal : Float64, vertical : Float64 = horizontal) : Rect
      width = Math.max(w - horizontal * 2, 0.0)
      height = Math.max(h - vertical * 2, 0.0)
      Rect.new(x + (w - width) / 2, y + (h - height) / 2, width, height)
    end

    # 四辺を外側へ広げる。押せる範囲を見た目の部品より広く取るのに使う。
    def expand(horizontal : Float64, vertical : Float64 = horizontal) : Rect
      Rect.new(x - horizontal, y - vertical, w + horizontal * 2, h + vertical * 2)
    end

    # 上から height だけを切り出す。四角より高い値を渡しても、四角の高さまでにする。
    def take_top(height : Float64) : Rect
      Rect.new(x, y, w, height.clamp(0.0, h))
    end

    # 上から height を除いた残り。
    def drop_top(height : Float64) : Rect
      cut = height.clamp(0.0, h)
      Rect.new(x, y + cut, w, h - cut)
    end

    # 下から height だけを切り出す。
    def take_bottom(height : Float64) : Rect
      cut = height.clamp(0.0, h)
      Rect.new(x, y + h - cut, w, cut)
    end

    # 下から height を除いた残り。
    def drop_bottom(height : Float64) : Rect
      Rect.new(x, y, w, h - height.clamp(0.0, h))
    end

    # 幅 width、高さ height の四角を、この四角の中に揃えて置く。
    # 横は align で、縦は中央に揃える。この四角より大きい値は、この四角の大きさまでにする。
    def place(width : Float64, height : Float64, align : Align = Align::Center) : Rect
      placed_w = width.clamp(0.0, w)
      placed_h = height.clamp(0.0, h)
      placed_x = case align
                 in .left?   then x
                 in .center? then x + (w - placed_w) / 2
                 in .right?  then x + w - placed_w
                 end
      Rect.new(placed_x, y + (h - placed_h) / 2, placed_w, placed_h)
    end

    def contains?(px : Float64, py : Float64) : Bool
      px >= x && px < right && py >= y && py < bottom
    end

    # この四角を押せる場所にする。
    def hit(action : String) : Hit
      Hit.new(x, y, w, h, action)
    end
  end

  # 四角を、行、列、格子に分ける。描かない。位置と大きさを計算して返すだけである。
  #
  # 分け方は Track の並びで決める。fixed は決まった大きさを取り、flex は残りを重みで分け合う。
  # 画面の大きさが変わっても、同じ並びで分け直せば配置が付いてくる。
  #
  # 内容が入り切らないとき（fixed の合計が四角より大きいとき）は、縮めずにそのまま並べる。
  # 後ろの四角が外へはみ出すので、呼ぶ側が Canvas#clip で切り落とすか、枚を分ける。
  # 黙って縮めると、字や押せる部品が Theme::Limits の下限を下回ることがあるためである。
  module Layout
    # 分けた 1 つ分の大きさの決め方。
    #
    # size は、fixed なら大きさそのもの、flex なら下限である。weight が 0 なら fixed として扱う。
    record Track, size : Float64, weight : Float64 = 0.0 do
      def flex? : Bool
        weight > 0.0
      end
    end

    # 決まった大きさを取る。
    def self.fixed(size : Float64) : Track
      Track.new(Math.max(size, 0.0))
    end

    # 残りを重みで分け合う。min より小さくはならない。
    def self.flex(weight : Float64 = 1.0, min : Float64 = 0.0) : Track
      Track.new(Math.max(min, 0.0), Math.max(weight, 0.0))
    end

    # 長さ total を tracks の並びで分け、それぞれの始まりと大きさを返す。gap は隣との間である。
    #
    # flex は、fixed と間を引いた残りを重みで分ける。
    # 分けた結果が下限を下回る flex は、下限で固定し、残りをほかの flex で分け直す。
    def self.split(total : Float64, tracks : Array(Track), gap : Float64 = 0.0) : Array({Float64, Float64})
      return [] of {Float64, Float64} if tracks.empty?

      sizes = tracks.map(&.size)
      flexible = tracks.each_index.select { |index| tracks[index].flex? }.to_a
      available = total - gap * (tracks.size - 1) - tracks.each.reject(&.flex?).sum(&.size)

      # 下限に届かない flex を固定しながら、残りを分け直す。固定するたびに 1 つ減るので、必ず終わる。
      until flexible.empty?
        weight = flexible.sum { |index| tracks[index].weight }
        short = flexible.select { |index| available * tracks[index].weight / weight < tracks[index].size }
        if short.empty?
          flexible.each { |index| sizes[index] = available * tracks[index].weight / weight }
          break
        end
        short.each { |index| available -= tracks[index].size }
        flexible -= short
      end

      offset = 0.0
      sizes.map do |size|
        start = offset
        offset += size + gap
        {start, size}
      end
    end

    # 四角を横に並べて分ける。高さは元の四角のままである。
    def self.row(rect : Rect, tracks : Array(Track), gap : Float64 = 0.0) : Array(Rect)
      split(rect.w, tracks, gap).map { |(start, size)| Rect.new(rect.x + start, rect.y, size, rect.h) }
    end

    # 四角を縦に並べて分ける。幅は元の四角のままである。
    def self.column(rect : Rect, tracks : Array(Track), gap : Float64 = 0.0) : Array(Rect)
      split(rect.h, tracks, gap).map { |(start, size)| Rect.new(rect.x, rect.y + start, rect.w, size) }
    end

    # 四角を格子に分ける。行ごとに、左から順の四角の並びを返す。
    def self.grid(
      rect : Rect, columns : Array(Track), rows : Array(Track), gap_x : Float64 = 0.0, gap_y : Float64 = gap_x,
    ) : Array(Array(Rect))
      xs = split(rect.w, columns, gap_x)
      split(rect.h, rows, gap_y).map do |(top, height)|
        xs.map { |(left, width)| Rect.new(rect.x + left, rect.y + top, width, height) }
      end
    end

    # 同じ高さの行を、上から count 個並べる。行の一覧を作るときに使う。
    # 四角に入り切らない行も返す。入る数は fit で確かめる。
    def self.rows(rect : Rect, count : Int32, height : Float64, gap : Float64 = 0.0) : Array(Rect)
      (0...Math.max(count, 0)).map { |index| Rect.new(rect.x, rect.y + index * (height + gap), rect.w, height) }
    end

    # 長さ total に、大きさ size のものが、間 gap を空けて幾つ入るか。枚送りの 1 枚の数を決めるのに使う。
    def self.fit(total : Float64, size : Float64, gap : Float64 = 0.0) : Int32
      return 0 if size <= 0.0 || total < size

      ((total + gap) / (size + gap)).floor.to_i
    end
  end
end
