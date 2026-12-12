require "json"
require "log"
require "./openvr_ffi"
require "./pointer"
require "./repository"

module OvrOverlaykit
  # libopenvr_api.so を dlopen して、自分で OpenVR を初期化する実装。Linux で使う。
  #
  # プロセスの中でほかに OpenVR を使う箇所が無いアプリに向く。
  # ほかの箇所がすでに初期化しているなら、SharedOpenVROverlay でその接続を借りる。
  class OpenVROverlay < OverlayRepository
    Log = ::Log.for("ovr_overlaykit")

    IVRSYSTEM_VERSION  = "IVRSystem_026"
    IVROVERLAY_VERSION = "IVROverlay_028"

    LIBRARY_NAME = "libopenvr_api.so"

    # SteamVR の bin の下で、この実行ファイルの CPU に合うライブラリが置かれるディレクトリ。
    {% if flag?(:aarch64) %}
      PLATFORM_DIRECTORY = "linuxarm64"
    {% else %}
      PLATFORM_DIRECTORY = "linux64"
    {% end %}

    # 登録されたランタイムが見つからないときに見る場所。
    # Steam Frame の SteamOS は、ここに SteamVR を置いている（実機で確かめた値）。
    FALLBACK_RUNTIME_DIRECTORY = "/opt/steamvr"

    # 接続が生きているかを確かめる間隔の既定。
    LIVENESS_INTERVAL = 1.second

    # liveness_interval は、SteamVR との接続が生きているかを確かめる間隔である。
    # 確かめるのは quit_requested? の中で、タブを作ってある間だけになる。
    def initialize(
      @library_path : String = "", @env : Hash(String, String) | ENV.class = ENV, *,
      @liveness_interval : Time::Span = LIVENESS_INTERVAL,
    )
      @library = Pointer(Void).null
      @shutdown_internal = nil.as(Proc(Nil)?)
      @system = Pointer(LibOpenVR::IVRSystemFnTable).null
      @overlay = Pointer(LibOpenVR::IVROverlayFnTable).null
      @opened = false
      # 直前に作ったタブのアイコンのハンドル。タブを消すときに、これも消す。
      @thumbnail = LibOpenVR::OVERLAY_HANDLE_INVALID
      # 直前に作ったタブのキー。接続が生きているかを確かめるときに、このキーで SteamVR へ問い合わせる。
      @key = nil.as(String?)
      @next_liveness_check = nil.as(Time::Instant?)
      # SteamVR との接続が切れたと分かったか。開き直すまで真のままにする。
      @lost = false
      @reported_init_error = nil.as(Int32?)
      @logged_library_path = nil.as(String?)
    end

    def opened? : Bool
      @opened
    end

    # 初期化には Background を渡す。
    # SteamVR が動いていなければ、この種別だけが SteamVR を起こさずに失敗する。
    # 呼び出し側はこの失敗を異常として扱わず、間隔を空けて開き直す。
    def open : Bool
      return true if @opened
      return false unless load_library

      init = resolve("VR_InitInternal2").try { |pointer| Proc(Int32*, Int32, UInt8*, UInt64).new(pointer, Pointer(Void).null) }
      shutdown = resolve("VR_ShutdownInternal").try { |pointer| Proc(Nil).new(pointer, Pointer(Void).null) }
      get_generic = resolve("VR_GetGenericInterface").try { |pointer| Proc(UInt8*, Int32*, Void*).new(pointer, Pointer(Void).null) }
      version_valid = resolve("VR_IsInterfaceVersionValid").try { |pointer| Proc(UInt8*, Bool).new(pointer, Pointer(Void).null) }
      unless init && shutdown && get_generic && version_valid
        Log.error { "#{LIBRARY_NAME} から必要な関数を解決できなかった" }
        return unload
      end

      error = 0
      init.call(pointerof(error), LibOpenVR::APPLICATION_TYPE_BACKGROUND, Pointer(UInt8).null)
      unless error == LibOpenVR::ERROR_NONE
        report_init_failure(error)
        return unload
      end
      @reported_init_error = nil
      @shutdown_internal = shutdown

      unless version_valid.call(IVRSYSTEM_VERSION.to_unsafe) && version_valid.call(IVROVERLAY_VERSION.to_unsafe)
        Log.error { "SteamVR が #{IVRSYSTEM_VERSION} と #{IVROVERLAY_VERSION} に対応していないため、ダッシュボードを出さない" }
        return close_and_unload
      end

      @system = get_generic.call("FnTable:#{IVRSYSTEM_VERSION}".to_unsafe, pointerof(error)).as(LibOpenVR::IVRSystemFnTable*)
      @overlay = get_generic.call("FnTable:#{IVROVERLAY_VERSION}".to_unsafe, pointerof(error)).as(LibOpenVR::IVROverlayFnTable*)
      if @system.null? || @overlay.null?
        Log.error { "OpenVR の FnTable を取得できなかった" }
        return close_and_unload
      end

      @opened = true
      @lost = false
      Log.info { "OpenVR を初期化した" }
      true
    end

    def close : Nil
      return unless @opened
      close_and_unload
    end

    # 前の接続で作ったものが SteamVR に残っていると、同じキーでは作れない（KeyInUse）。
    # そのときは残っているものを消して 1 回だけ作り直す。
    def create_dashboard(key : String, name : String, width_m : Float32) : UInt64?
      return nil unless @opened

      create = Proc(UInt8*, UInt8*, UInt64*, UInt64*, Int32).new(@overlay.value.create_dashboard_overlay, Pointer(Void).null)
      main = LibOpenVR::OVERLAY_HANDLE_INVALID
      thumbnail = LibOpenVR::OVERLAY_HANDLE_INVALID
      error = create.call(key.to_unsafe, name.to_unsafe, pointerof(main), pointerof(thumbnail))
      if error == LibOpenVR::OVERLAY_ERROR_KEY_IN_USE
        find = Proc(UInt8*, UInt64*, Int32).new(@overlay.value.find_overlay, Pointer(Void).null)
        stale = LibOpenVR::OVERLAY_HANDLE_INVALID
        destroy(stale) if find.call(key.to_unsafe, pointerof(stale)) == LibOpenVR::ERROR_NONE
        error = create.call(key.to_unsafe, name.to_unsafe, pointerof(main), pointerof(thumbnail))
      end
      return nil unless check("CreateDashboardOverlay", error)

      width = Proc(UInt64, Float32, Int32).new(@overlay.value.set_overlay_width_in_meters, Pointer(Void).null)
      check("SetOverlayWidthInMeters", width.call(main, width_m))
      @thumbnail = thumbnail
      @key = key
      @next_liveness_check = nil
      main
    end

    def destroy(handle : UInt64) : Nil
      return unless @opened

      @key = nil
      # 接続が切れていれば、タブは SteamVR と一緒に無くなっている。切れた接続へは頼まない。
      if @lost
        @thumbnail = LibOpenVR::OVERLAY_HANDLE_INVALID
        return
      end

      hide = Proc(UInt64, Int32).new(@overlay.value.hide_overlay, Pointer(Void).null)
      destroy = Proc(UInt64, Int32).new(@overlay.value.destroy_overlay, Pointer(Void).null)
      hide.call(handle)
      destroy.call(handle)
      # アイコンも続けて消す。タブを消して作り直す手順（DashboardTab の recreate_delays）は、
      # 両方を消す形で実機の動きを確かめてある。SteamVR が先に消していれば、エラーが返るだけである。
      unless @thumbnail == LibOpenVR::OVERLAY_HANDLE_INVALID
        hide.call(@thumbnail)
        destroy.call(@thumbnail)
      end
      @thumbnail = LibOpenVR::OVERLAY_HANDLE_INVALID
    end

    def set_raw(handle : UInt64, pixels : Bytes, width : Int32, height : Int32) : Bool
      return false unless @opened
      return false unless pixels.size == width * height * 4

      call = Proc(UInt64, Void*, UInt32, UInt32, UInt32, Int32).new(@overlay.value.set_overlay_raw, Pointer(Void).null)
      check("SetOverlayRaw", call.call(handle, pixels.to_unsafe.as(Void*), width.to_u32, height.to_u32, 4_u32))
    end

    def set_thumbnail(pixels : Bytes, width : Int32, height : Int32) : Bool
      return false unless @opened
      return false if @thumbnail == LibOpenVR::OVERLAY_HANDLE_INVALID
      return false unless pixels.size == width * height * 4

      call = Proc(UInt64, Void*, UInt32, UInt32, UInt32, Int32).new(@overlay.value.set_overlay_raw, Pointer(Void).null)
      check("SetOverlayRaw", call.call(@thumbnail, pixels.to_unsafe.as(Void*), width.to_u32, height.to_u32, 4_u32))
    end

    def enable_pointer(handle : UInt64, width : Int32, height : Int32) : Bool
      return false unless @opened

      check("SetOverlayInputMethod / SetOverlayMouseScale", OverlayPointer.enable(@overlay, handle, width, height))
    end

    def enable_close(handle : UInt64) : Bool
      return false unless @opened

      check("SetOverlayFlag", OverlayPointer.enable_close(@overlay, handle))
    end

    def haptic(handle : UInt64, seconds : Float64 = 0.02, frequency : Float64 = 150.0, amplitude : Float64 = 0.5) : Bool
      return false unless @opened

      check("TriggerLaserMouseHapticVibration", OverlayPointer.haptic(@overlay, handle, seconds, frequency, amplitude))
    end

    def input(handle : UInt64, height : Int32) : Input
      return Input.new([] of Click) unless @opened

      OverlayPointer.input(@overlay, handle, height)
    end

    def show_keyboard(handle : UInt64, description : String, text : String, multiline : Bool) : Bool
      return false unless @opened

      check("ShowKeyboardForOverlay", OverlayPointer.show_keyboard(@overlay, handle, description, text, multiline))
    end

    def visible?(handle : UInt64) : Bool
      return false unless @opened

      Proc(UInt64, Bool).new(@overlay.value.is_overlay_visible, Pointer(Void).null).call(handle)
    end

    # 終了のイベントを受けたら、終了してよいと SteamVR へ答える。
    # 答えないと、SteamVR は応答を待ってから強制的に切る。
    #
    # SteamVR が終了のイベントを出さずに落ちたときも、真を返す。
    # このときは接続が切れているので、開き直すには、呼ぶ側が close してから open する。
    # DashboardTab は、真が返るとその手順を踏む。
    def quit_requested?(now : Time::Instant = Time.instant) : Bool
      return false unless @opened
      return true if @lost

      poll = Proc(LibOpenVR::PVREvent, UInt32, Bool).new(@system.value.poll_next_event, Pointer(Void).null)
      event = uninitialized LibOpenVR::VREvent
      quit = false
      while poll.call(pointerof(event), sizeof(LibOpenVR::VREvent).to_u32)
        quit = true if event.event_type == LibOpenVR::EVENT_QUIT
      end
      if quit
        Proc(Nil).new(@system.value.acknowledge_quit_exiting, Pointer(Void).null).call
        return true
      end

      lost_connection?(now)
    end

    # libopenvr_api.so を探す場所。
    #
    # 指定が無ければ、OpenVR 標準のパス設定ファイル（openvrpaths.vrpath）の runtime 配列を先に見る。
    # 利用者が登録したランタイムを優先するためである。どれにも無ければ、SteamOS が SteamVR を置く場所を見る。
    def self.library_candidates(configured : String, env = ENV) : Array(String)
      return [configured] unless configured.empty?

      runtimes = runtime_directories(env)
      runtimes << FALLBACK_RUNTIME_DIRECTORY
      runtimes.uniq.map { |directory| File.join(directory, "bin", PLATFORM_DIRECTORY, LIBRARY_NAME) }
    end

    # openvrpaths.vrpath の runtime 配列。読めなければ空を返す。
    def self.runtime_directories(env = ENV) : Array(String)
      config_home = env["XDG_CONFIG_HOME"]?.presence || File.join(env["HOME"]?.presence || Path.home.to_s, ".config")
      vrpath = File.join(config_home, "openvr", "openvrpaths.vrpath")
      return [] of String unless File.exists?(vrpath)

      JSON.parse(File.read(vrpath))["runtime"].as_a.compact_map(&.as_s?)
    rescue exception
      Log.warn(exception: exception) { "openvrpaths.vrpath を読めなかった: #{vrpath}" }
      [] of String
    end

    private def load_library : Bool
      return true unless @library.null?

      OpenVROverlay.library_candidates(@library_path, @env).each do |path|
        next unless File.exists?(path)

        handle = LibC.dlopen(path, LibC::RTLD_NOW | LibC::RTLD_LOCAL)
        if handle.null?
          message = LibC.dlerror
          Log.warn { "#{path} を開けなかった: #{message.null? ? "(理由不明)" : String.new(message)}" }
          next
        end

        @library = handle
        # 場所が変わったときだけ info で書く。SteamVR を起動していない間、open は毎回ここを通る。
        if @logged_library_path == path
          Log.debug { "#{LIBRARY_NAME} をロードした: #{path}" }
        else
          @logged_library_path = path
          Log.info { "#{LIBRARY_NAME} をロードした: #{path}" }
        end
        return true
      end
      false
    end

    private def resolve(name : String) : Void*?
      pointer = LibC.dlsym(@library, name)
      pointer.null? ? nil : pointer
    end

    # SteamVR を起動していない間はここを必ず通る。異常ではないので debug に留める。
    # それ以外の失敗は、番号が変わったときだけ warn で書く。
    private def report_init_failure(error : Int32) : Nil
      if error == LibOpenVR::ERROR_NO_SERVER_FOR_BACKGROUND_APP
        Log.debug { "SteamVR が動いていないため OpenVR を初期化しなかった" }
        @reported_init_error = nil
        return
      end
      if @reported_init_error == error
        Log.debug { "OpenVR の初期化に失敗した (#{error})" }
        return
      end

      @reported_init_error = error
      Log.warn { "OpenVR の初期化に失敗した (#{error})" }
    end

    # SteamVR との接続が切れたかを、間隔を空けて確かめる。
    #
    # 作ってあるタブを、キーから探すように頼む（FindOverlay）。
    # キーは SteamVR の全体で 1 つなので、この問い合わせは SteamVR が答える。
    # タブがあるのに探せなければ、SteamVR が落ちたか、起動し直されている。
    # タブを作っていない間は確かめない。その間に切れていれば、次にタブを作るところで失敗する。
    private def lost_connection?(now : Time::Instant) : Bool
      key = @key || return false
      next_check = @next_liveness_check
      return false if next_check && now < next_check
      @next_liveness_check = now + @liveness_interval

      find = Proc(UInt8*, UInt64*, Int32).new(@overlay.value.find_overlay, Pointer(Void).null)
      found = LibOpenVR::OVERLAY_HANDLE_INVALID
      error = find.call(key.to_unsafe, pointerof(found))
      return false if error == LibOpenVR::ERROR_NONE

      Log.warn { "SteamVR との接続が切れた（FindOverlay が #{error} を返した）" }
      @lost = true
      true
    end

    private def check(operation : String, error : Int32) : Bool
      return true if error == LibOpenVR::ERROR_NONE
      Log.error { "#{operation} が失敗した (#{error})" }
      false
    end

    private def close_and_unload : Bool
      @shutdown_internal.try(&.call)
      @shutdown_internal = nil
      @system = Pointer(LibOpenVR::IVRSystemFnTable).null
      @overlay = Pointer(LibOpenVR::IVROverlayFnTable).null
      @thumbnail = LibOpenVR::OVERLAY_HANDLE_INVALID
      @key = nil
      @next_liveness_check = nil
      @lost = false
      @opened = false
      unload
    end

    # 読み込んだままにしない。SteamVR の更新でライブラリが置き換わっても、古いものを掴んだままになる。
    private def unload : Bool
      LibC.dlclose(@library) unless @library.null?
      @library = Pointer(Void).null
      false
    end
  end
end
