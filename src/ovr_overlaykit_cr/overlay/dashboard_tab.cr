require "log"
require "./repository"

module OvrOverlaykit
  # ダッシュボードのタブを、SteamVR の起動と終了に合わせて作り、消す。
  #
  # 主ループから tick を 1 拍ごとに呼ぶ。tick は、いま使えるタブのハンドルを返す。
  # SteamVR が動いていない間と、タブを作り直している間は nil を返す。
  # アプリはハンドルが返った拍だけ、入力を読み、画面を渡す。
  #
  # 受け持つのは次の 4 つである。画面の中身と、入力の扱いは持たない。
  #
  # - SteamVR へつながるまで、間隔（retry_interval）を空けて開き直す。
  # - 接続が切れたら、前の接続で作ったタブを忘れ、つながり直したら作り直す。
  # - SteamVR が終了しようとしていたら、タブを消して接続を閉じる。終了を知らせずに落ちたと分かったときも同じにする。
  # - タブが Steam のバーに載らなかった場合に備えて、時間を空けて作り直す（recreate_delays）。
  #
  # ```
  # tab = OvrOverlaykit::DashboardTab.new(overlay, "example.dashboard", "Example", 2.4_f32)
  # tab.on_create = ->(handle : UInt64) { overlay.enable_pointer(handle, 1280, 800); nil }
  # loop do
  #   if handle = tab.tick
  #     input = overlay.input(handle, 800)
  #     # 入力を処理し、内容が変わっていたら set_raw で渡す
  #   end
  #   sleep 50.milliseconds
  # end
  # ```
  class DashboardTab
    Log = ::Log.for("ovr_overlaykit")

    # SteamVR へつなぎ直す間隔の既定。
    RETRY_INTERVAL = 30.seconds
    # タブを消してから作り直すまでに空ける長さの既定。
    #
    # 消してすぐ作ると、Steam の UI は消えたことも作られたことも拾わなかった（Steam Frame の実機、2026-12-06）。
    RECREATE_GAP = 5.seconds

    # タブを作った直後に呼ぶ。作り直したときも呼ぶ。
    # レーザーの操作や「閉じる」を有効にし、アイコンと最初の画面を渡すのに使う。
    property on_create : Proc(UInt64, Nil) = ->(_handle : UInt64) { }
    # タブが使えなくなった直後に呼ぶ。接続が切れたとき、消したとき、作り直すために消したときである。
    # 前のタブに合わせて持っていた状態（描いた内容、押せる場所）を捨てるのに使う。
    property on_lose : Proc(Nil) = -> { }

    # いま使えるタブのハンドル。無ければ nil。
    getter handle : UInt64?
    # 直前の tick の時点で、タブが見えていたか。
    getter? visible : Bool = false
    # いまの接続で、作り直しを何回行ったか。
    getter recreate_count : Int32 = 0

    # recreate_delays は、タブを作ってから作り直すまでの長さを、試す順に並べたものである。
    # 空なら作り直さない。タブが 1 度でも見えたら、バーに載っていると分かるので、残りは試さない。
    #
    # Steam を再起動した直後は、Steam の UI がまだ起動の途中で、SteamVR にタブがあってもバーに載らないことがある。
    # 載ったかどうかを OpenVR から知る方法は無いので、時間を空けて作り直す。
    # Steam Frame の実機では、30 秒後の 1 回では足りず、間隔を延ばしながら数回試す必要があった。
    def initialize(
      @repository : OverlayRepository, @key : String, @name : String, @width_m : Float32, *,
      @retry_interval : Time::Span = RETRY_INTERVAL,
      @recreate_delays : Array(Time::Span) = [] of Time::Span,
      @recreate_gap : Time::Span = RECREATE_GAP,
    )
      @handle = nil.as(UInt64?)
      @next_open = nil.as(Time::Instant?)
      @recreate_at = nil.as(Time::Instant?)
      @create_at = nil.as(Time::Instant?)
    end

    # タブがあるか。
    def active? : Bool
      !@handle.nil?
    end

    # 1 拍進める。いま使えるタブのハンドルを返す。
    def tick(now : Time::Instant = Time.instant) : UInt64?
      if @repository.opened?
        if @repository.quit_requested?
          Log.info { "SteamVR が終了するか、接続が切れたため、ダッシュボードのタブを消す" }
          # 終了の途中でつなぎ直すと、SteamVR の終了を待たせる。
          # 接続が切れたときも、SteamVR が起動し直されるまでは開けないので、同じ間隔を空ける。
          release(now + @retry_interval)
          return nil
        end
      else
        # 接続がこちらの知らないうちに閉じていたら、前の接続で作ったタブはもう無い。
        forget
        return nil unless reopen(now)
      end

      handle = @handle || create(now)
      return nil unless handle

      # 作った拍でも見る。作ってすぐ見えたタブは、バーに載っている。
      @visible = @repository.visible?(handle)
      return nil if recreate_if_due(now)
      handle
    end

    # タブを消し、接続を閉じる。次の tick から、間隔を待たずにつなぎ直す。
    # retry_at を渡すと、その時刻まではつなぎ直さない。
    #
    # 画面を受け取っている途中のタブを残したまま OpenVR を閉じると、SteamVR 側が落ちた例がある。
    # アプリが OpenVR を閉じる前にも、これを呼ぶ。
    def release(retry_at : Time::Instant? = nil) : Nil
      @handle.try { |handle| @repository.destroy(handle) }
      forget
      @repository.close
      @next_open = retry_at
    end

    # 接続を開き直す。開けたら真を返す。
    private def reopen(now : Time::Instant) : Bool
      next_open = @next_open
      return false if next_open && now < next_open
      # 間隔を空けるのは、開けなかったときだけにする。
      # つながっていた接続が入れ替わったとき（SteamVR の再起動）は、待たずに作り直せる。
      unless @repository.open
        @next_open = now + @retry_interval
        return false
      end

      @next_open = nil
      true
    end

    private def create(now : Time::Instant) : UInt64?
      # 作り直しのために消した後は、recreate_gap が過ぎるまで作らない。
      create_at = @create_at
      return nil if create_at && now < create_at

      handle = @repository.create_dashboard(@key, @name, @width_m)
      unless handle
        # 作れない理由が接続の側にあることがある。閉じて、間隔を空けて開き直す。
        release(now + @retry_interval)
        return nil
      end

      @handle = handle
      @visible = false
      @create_at = nil
      @recreate_at = @recreate_delays[@recreate_count]?.try { |delay| now + delay }
      Log.info { "ダッシュボードのタブを作った" }
      @on_create.call(handle)
      # on_create の中で release されたら、タブはもう無い。
      @handle
    end

    # 予定の時刻を過ぎていたら、作り直すためにタブを消す。消したら真を返す。
    #
    # タブが見えたなら、Steam のバーに載っている。バーに載っていないタブは開けないためである。
    # その場合は予定を取り消す。開いている最中のタブを消すことも、これで避けられる。
    private def recreate_if_due(now : Time::Instant) : Bool
      recreate_at = @recreate_at || return false
      if @visible
        @recreate_at = nil
        return false
      end
      return false if now < recreate_at

      @recreate_count += 1
      Log.info { "タブがバーに載っていない場合に備えて、タブを消して作り直す（#{@recreate_count}/#{@recreate_delays.size} 回目）" }
      @handle.try { |handle| @repository.destroy(handle) }
      @handle = nil
      @recreate_at = nil
      @create_at = now + @recreate_gap
      @on_lose.call
      true
    end

    # タブと、作り直しの予定を忘れる。SteamVR へは何も頼まない。
    private def forget : Nil
      had = !@handle.nil?
      @handle = nil
      @visible = false
      @recreate_at = nil
      @create_at = nil
      @recreate_count = 0
      @on_lose.call if had
    end
  end
end
