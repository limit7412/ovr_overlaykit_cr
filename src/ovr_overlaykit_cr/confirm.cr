module OvrOverlaykit
  # 2 回押しの確認。
  #
  # 取り消せない操作（機器の切断、アプリの終了など）は、同じ場所を 2 回押したときだけ動かす。
  # VR の中ではレーザーが誤って触れやすく、確認のダイアログも出せないためである。
  # 1 回目で確認待ちになり、timeout のうちに同じ対象をもう一度押すと通る。
  # 別の対象を押すと、確認待ちはそちらへ移る。
  #
  # 持つのは確認待ちの対象と、その時刻だけである。対象の名前はアプリが決める。
  # 画面は armed?(対象) を見て、確認の文言と色で描く（Widgets#danger_button の armed など）。
  class Confirm
    # 確認待ちを取り消すまでの時間の既定。
    DEFAULT_TIMEOUT = 4.seconds

    # 確認待ちの対象。無ければ nil である。
    getter armed : String?

    def initialize(@timeout : Time::Span = DEFAULT_TIMEOUT)
    end

    # 対象を押す。2 回目で通ったら真を返し、確認待ちを解く。1 回目なら、その対象を確認待ちにして偽を返す。
    #
    # 期限を過ぎた確認待ちは、押した時点で先に取り消す。期限の後の 2 回目は、1 回目として扱う。
    def press(target : String, now : Time::Instant = Time.instant) : Bool
      expire(now)
      if @armed == target
        clear
        return true
      end

      @armed = target
      @armed_at = now
      false
    end

    def armed?(target : String) : Bool
      @armed == target
    end

    # 期限を過ぎた確認待ちを取り消す。取り消したら真を返すので、呼ぶ側は画面を描き直す。
    #
    # 主ループの拍ごとに、押下を処理する前に呼ぶ。
    def expire(now : Time::Instant = Time.instant) : Bool
      armed_at = @armed_at
      return false unless armed_at && now - armed_at >= @timeout

      clear
      true
    end

    # 確認待ちを解く。確認待ちだったら真を返す。
    def clear : Bool
      was = !@armed.nil?
      @armed = nil
      @armed_at = nil
      was
    end
  end
end
