module OvrOverlaykit
  # 中で送れる欄を、直前に描いたときの様子。
  #
  # first は実際に出した最初の行（0 から）、last は first に取れる最大の値である。
  record ScrollState, first : Int32, last : Int32

  # 中で送れる欄の、文の範囲。トリガーで掴んで送れる範囲を表す。
  #
  # 右端の送るボタンとつまみの列は入れない。そこは押す場所である。
  # line_h は 1 行の高さで、掴んで動かした距離を行数へ直すのに使う。
  record ScrollArea, x : Float64, y : Float64, w : Float64, h : Float64, line_h : Float64 do
    def contains?(px : Float64, py : Float64) : Bool
      px >= x && px < x + w && py >= y && py < y + h
    end
  end

  # 中で送れる欄の、つまみが動く溝。トリガーでつまみを掴める範囲を表す。
  #
  # 見た目の溝は細いが、掴める幅は送るボタンと同じ列の幅に取る。レーザーで細い溝を狙わせないためである。
  # thumb_y と thumb_h は、つまみの上端と高さである。
  record ScrollTrack, x : Float64, y : Float64, w : Float64, h : Float64, thumb_y : Float64, thumb_h : Float64 do
    def contains?(px : Float64, py : Float64) : Bool
      px >= x && px < x + w && py >= y && py < y + h
    end

    # つまみの上にあるか。
    def thumb?(py : Float64) : Bool
      py >= thumb_y && py < thumb_y + thumb_h
    end
  end

  # 中で送れる欄を描くものが答えること。Scroller は、これを通して直前に描いた欄の様子を知る。
  #
  # 欄を描かなかったときは、どれも nil を返す。つまみを描かなかったときは scroll_track だけが nil になる。
  module Scrollable
    abstract def scroll_state : ScrollState?
    abstract def scroll_area : ScrollArea?
    abstract def scroll_track : ScrollTrack?
  end

  # 中で送れる欄を、レーザーとスティックで送る。
  #
  # 持つのは「何行目から出すか」（position）と、掴んでいる間、惰性で動いている間の様子である。
  # 描くのは Scrollable の側で、ここは次に出す行を決めるだけである。
  #
  # 欄の文の上でトリガーを引くと、欄を掴む。掴んでいる間は、レーザーを動かした分だけ欄を送る。
  # 掴んだまま欄の外へ動かしても、離すまでは送り続ける。
  # 文を掴んで、動かしながら離すと、欄は惰性で動き続ける。つまみを掴んだときは、離した位置で止まる。
  # つまみは位置を直に決める操作で、離したあとに動くと、決めた位置からずれる。
  class Scroller
    # 惰性の速さが元の約 37%（1/e）へ落ちるまでの秒数。離したあとに進む行数は、離したときの速さにこの値を掛けたものになる。
    GLIDE_TAU = 0.35
    # 離したときの速さがこれに満たなければ、惰性で動かさない（行/秒）。ゆっくり動かして止めた位置を保つためである。
    GLIDE_START = 4.0
    # 惰性の速さがこれを下回ったら止める（行/秒）。
    GLIDE_STOP = 1.5
    # 惰性の速さの上限（行/秒）。レーザーが跳ねたときに、欄の端まで飛ばさない。
    GLIDE_MAX = 80.0
    # 離したときの速さを測る長さ。離す直前の、この長さの間の動きから求める。
    GLIDE_WINDOW = 120.milliseconds
    # スティックで 1 刻み送ったときに動かす行数。
    SCROLL_LINES = 3

    # 掴んだときの、レーザーの縦の位置と、そのとき出していた最初の行。
    #
    # offset は、つまみを掴んだときだけ持つ。つまみの上端から、掴んだ位置までの距離である。
    # nil なら、欄の文を掴んでいる。
    private record Grab, y : Float64, position : Int32, offset : Float64? = nil

    # 惰性で動いている間の様子。
    #
    # position は出す最初の行を小数で表したもの、velocity は 1 秒に進む行数（正は先へ）、at は最後に進めた時刻である。
    private record Glide, position : Float64, velocity : Float64, at : Time::Instant

    # 何行目から出すか（0 から）。欄の終わりを越えた値を入れてもよい。描いたあとに sync で実際の位置へ合わせる。
    property position : Int32 = 0

    def initialize(@target : Scrollable)
      @grab = nil.as(Grab?)
      # 文を掴んでいる間の、レーザーの縦の位置の記録（時刻と位置）。離したときの速さを求めるのに使う。
      @trail = [] of {Time::Instant, Float64}
      @glide = nil.as(Glide?)
    end

    # 掴んでいるか。
    def grabbing? : Bool
      !@grab.nil?
    end

    # 惰性で動いているか。
    def gliding? : Bool
      !@glide.nil?
    end

    # 描いたあとに呼ぶ。頼んだ位置を、実際に出した位置へ合わせる。
    # 合わせないと、欄の終わりを越えて頼んだあと、戻すときに越えた分だけ余計に押すことになる。
    def sync : Nil
      @position = @target.scroll_state.try(&.first) || 0
    end

    # 欄を先頭へ戻す。ページやタブを替えたときに呼ぶ。
    #
    # 掴んでいるものと惰性も捨てる。どちらも替える前の欄の位置を覚えているので、
    # 残すと、替えた先の欄が先頭から途中へ飛ぶ。
    def reset : Nil
      @position = 0
      forget
    end

    # 掴んでいるものと惰性を捨てる。タブが使えなくなったときに呼ぶ。
    def forget : Nil
      @grab = nil
      @glide = nil
    end

    # 惰性を止める。何かを押したときに呼ぶ。
    def stop_glide : Nil
      @glide = nil
    end

    # トリガーを引いた。位置にあるものを掴む。出す行が変わったら真を返す。
    #
    # つまみの上なら、つまみの中の掴んだ位置を保ったまま動かす。
    # 溝の、つまみの無いところなら、つまみの中央をそこへ合わせてから掴む。デスクトップのスクロールバーと同じである。
    def press(x : Float64, y : Float64, now : Time::Instant) : Bool
      # 惰性で動いている欄は、トリガーを引いたところで止める。
      @glide = nil
      @grab = nil
      track = @target.scroll_track
      if track && track.contains?(x, y)
        on_thumb = track.thumb?(y)
        @grab = Grab.new(y, @position, on_thumb ? y - track.thumb_y : track.thumb_h / 2)
        return on_thumb ? false : drag(y)
      end

      area = @target.scroll_area
      if area && area.contains?(x, y)
        @grab = Grab.new(y, @position)
        @trail.clear
        @trail << {now, y}
      end
      false
    end

    # レーザーが動いた。掴んでいれば、動かした分だけ送る。出す行が変わったら真を返す。
    def move(y : Float64, now : Time::Instant) : Bool
      track(y, now) if @grab.try(&.offset.nil?)
      drag(y)
    end

    # レーザーがタブの外へ出た。掴んでいるものを手放す。
    def leave : Nil
      @grab = nil
    end

    # トリガーを離した。掴んでいなければ nil を返す。掴んでいたら、出す行が変わったかを返す。
    #
    # 掴んでいて離したときは、呼ぶ側は離した位置のボタンを押さない。
    # 欄を送るつもりで動かした先に、たまたまボタンがあるだけである。
    def release(y : Float64, now : Time::Instant) : Bool?
      grab = @grab
      return nil unless grab

      moved = drag(y)
      @glide = glide_from(grab, y, now) unless grab.offset
      @grab = nil
      moved
    end

    # 惰性で動いている欄を、前に進めてからの時間のぶん進める。出す行が変わったら真を返す。
    #
    # 速さは時間とともに一定の割合で落とす。進む距離は、その速さを時間で積み上げたものである。
    # 拍の間隔が揃っていなくても、同じ時間が経てば同じ位置になる。
    # 欄の端へ着くか、速さが落ちきったら止める。
    def glide(now : Time::Instant) : Bool
      glide = @glide
      return false unless glide
      state = @target.scroll_state
      unless state
        @glide = nil
        return false
      end

      seconds = (now - glide.at).total_seconds
      return false unless seconds > 0

      decay = Math.exp(-seconds / GLIDE_TAU)
      last = state.last.to_f
      position = (glide.position + glide.velocity * GLIDE_TAU * (1.0 - decay)).clamp(0.0, last)
      velocity = glide.velocity * decay
      stopped = velocity.abs < GLIDE_STOP || position <= 0.0 || position >= last
      @glide = stopped ? nil : Glide.new(position, velocity, now)

      target = position.round.to_i
      return false if target == @position

      @position = target
      true
    end

    # スティックやタッチパッドで送った量だけ送る。出す行が変わったら真を返す。
    #
    # 送る先は、直前に描いた欄である。欄が出ていない画面では何もしない。
    def scroll(amount : Float64) : Bool
      return false if amount.zero?
      state = @target.scroll_state
      return false unless state

      # 正は上へ送る向きなので、出す行は前へ戻る。1 刻みに満たない量でも、1 行は動かす。
      lines = (amount.abs * SCROLL_LINES).round.to_i.clamp(1, state.last + 1)
      target = (amount > 0 ? @position - lines : @position + lines).clamp(0, state.last)
      # スティックで送ったら、惰性は止める。2 つの動きが重なると、どこまで送ったかが分からなくなる。
      @glide = nil
      return false if target == @position

      @position = target
      true
    end

    # 文を掴んでいる間の、レーザーの位置を記録する。速さを測る長さより古い記録は捨てる。
    private def track(y : Float64, now : Time::Instant) : Nil
      @trail.reject! { |sample| now - sample[0] > GLIDE_WINDOW }
      @trail << {now, y}
    end

    # 掴んだ位置からレーザーを動かした分だけ送る。出す行が変わったら真を返す。
    private def drag(y : Float64) : Bool
      grab = @grab
      return false unless grab
      state = @target.scroll_state
      unless state
        # 掴んでいる間に、欄の無い画面へ替わった。
        @grab = nil
        return false
      end

      target = grab.offset ? thumb_target(grab, y, state) : text_position(grab, y, state).try(&.round.to_i)
      return false if target.nil? || target == @position

      @position = target
      true
    end

    # 文を掴んでいるときの、出す最初の行を小数で求める。欄の範囲へ収めて返す。
    #
    # 送る量は、掴んだときの位置から数える。前の拍からの差を足していくと、1 行に満たない動きが切り捨てられ、
    # ゆっくり動かしたときに欄が動かない。
    # 上へ動かすと文も上へ動き、先の行が出る。スマートフォンの画面を指で送るのと同じ向きである。
    private def text_position(grab : Grab, y : Float64, state : ScrollState) : Float64?
      area = @target.scroll_area
      return nil unless area

      (grab.position + (grab.y - y) / area.line_h).clamp(0.0, state.last.to_f)
    end

    # つまみを掴んでいるときに、出す最初の行を求める。
    #
    # つまみの上端が溝のどこにあるかを、全体のうちの位置へ直す。文を掴むときと違い、下へ動かすと先の行が出る。
    private def thumb_target(grab : Grab, y : Float64, state : ScrollState) : Int32?
      track = @target.scroll_track
      offset = grab.offset
      return nil unless track && offset

      range = track.h - track.thumb_h
      return nil unless range > 0

      top = (y - offset - track.y).clamp(0.0, range)
      (top / range * state.last).round.to_i
    end

    # 文を掴んで離したときの速さから、惰性の動きを作る。動かさないなら nil を返す。
    #
    # 速さは、離す直前の短い間に動いた距離を、その間の時間で割って求める。
    # 動かしたあとに止めてから離すと、止めていた時間のぶん速さが落ち、惰性は付かない。
    private def glide_from(grab : Grab, y : Float64, now : Time::Instant) : Glide?
      state = @target.scroll_state
      area = @target.scroll_area
      return nil unless state && area && state.last > 0

      since = @trail.find { |sample| now - sample[0] <= GLIDE_WINDOW }
      @trail.clear
      return nil unless since

      seconds = (now - since[0]).total_seconds
      return nil unless seconds > 0

      velocity = ((since[1] - y) / area.line_h / seconds).clamp(-GLIDE_MAX, GLIDE_MAX)
      return nil if velocity.abs < GLIDE_START

      position = text_position(grab, y, state)
      position ? Glide.new(position, velocity, now) : nil
    end
  end
end
