module OvrOverlaykit
  # 長押し。
  #
  # 同じ場所を押したまま duration が過ぎたら、その対象の長押しとして通す。
  # 押している間にレーザーが slop より大きく動くか、タブの外へ出ると、取り消す。
  # 手ぶれで少し動くのは許す。
  #
  # 持つのは、押している対象と、押した位置と時刻だけである。対象の名前はアプリが決める（Hit の action など）。
  # レーザーの動き（Input#pointer）を press、move、release、leave へ渡し、主ループの拍ごとに tick を呼ぶ。
  # tick は、長押しが通った拍に 1 回だけ対象を返す。
  #
  # 長押しが通ったあとに離したときは、release が真を返す。呼ぶ側は、その離した動きを普通の押下として扱わない。
  # 押している間の進み具合は progress で取れるので、画面に出せる。
  class LongPress
    # 長押しと見なすまでの時間の既定。
    DEFAULT_DURATION = 600.milliseconds
    # 押した位置から、ここまで動いても押したままと見なす距離の既定。画素で表す。
    DEFAULT_SLOP = 24.0

    # 押している対象。押していないか、取り消されたら nil である。
    getter target : String?

    def initialize(@duration : Time::Span = DEFAULT_DURATION, @slop : Float64 = DEFAULT_SLOP)
      @x = 0.0
      @y = 0.0
      @fired = false
    end

    # 対象を押し始めた。target が nil（押せる場所の外を押した）なら、何も始めない。
    def press(target : String?, x : Float64, y : Float64, now : Time::Instant = Time.instant) : Nil
      cancel
      return unless target

      @target = target
      @pressed_at = now
      @x = x
      @y = y
    end

    # レーザーが動いた。押した位置から slop より離れたら取り消す。取り消したら真を返す。
    #
    # 長押しが通ったあとは取り消さない。通ったことは、離すまで覚えておく。
    def move(x : Float64, y : Float64) : Bool
      return false unless holding?
      return false if Math.hypot(x - @x, y - @y) <= @slop

      cancel
      true
    end

    # 離した。長押しが通ったあとなら真を返す。どちらでも、押していない状態へ戻る。
    def release : Bool
      fired = @fired
      cancel
      fired
    end

    # レーザーがタブの外へ出た。押していない状態へ戻る。
    def leave : Nil
      cancel
    end

    # 押したまま duration が過ぎていたら、対象を返す。返すのは、通った拍の 1 回だけである。
    def tick(now : Time::Instant = Time.instant) : String?
      return nil unless holding?

      pressed_at = @pressed_at
      return nil unless pressed_at && now - pressed_at >= @duration

      @fired = true
      @target
    end

    # 押していて、まだ長押しが通っていないか。
    def holding? : Bool
      !@target.nil? && !@fired
    end

    # 長押しが通って、まだ離していないか。
    def fired? : Bool
      @fired
    end

    # 長押しまでの進み具合を 0.0 から 1.0 で返す。押していなければ 0.0、通ったあとは 1.0 である。
    def progress(now : Time::Instant = Time.instant) : Float64
      return 1.0 if @fired

      pressed_at = @pressed_at
      return 0.0 unless pressed_at && @target
      return 1.0 if @duration <= Time::Span.zero

      ((now - pressed_at) / @duration).clamp(0.0, 1.0)
    end

    # 押していない状態へ戻す。画面を替えたときなど、押している対象が無くなったときに呼ぶ。
    def cancel : Nil
      @target = nil
      @pressed_at = nil
      @fired = false
    end

    @pressed_at : Time::Instant?
  end
end
