require "./models"

module OvrOverlaykit
  # 設定画面の値を持ち、行を組み立てる入れ物。アプリはこれを継いで、自分の設定画面を作る。
  #
  # 画面の値は、行の名前をキーにした 4 つの入れ物（文字、チェック、選択、数値）に持つ。
  # 継いだクラスは、設定をこの入れ物へ流し込み、行を作る小道具（check、choice、spin など）でタブを組み立てる。
  # 行を作ると、押されたとき（press）と打たれたとき（input）の処理も一緒に登録される。
  #
  # 保存の流れは、継いだクラスが選ぶ。
  # 下書きにして保存のボタンで書く流れでは、edited? を見て「保存していない変更がある」を出し、保存のときに入れ物から設定を組み立てる。
  # 押すたびに保存する流れでは、touch を上書きして、そこで設定を書く。
  abstract class SettingsForm
    # 0.0〜1.0 の割合の目盛り。0.01 刻みで持つ。
    SLIDER_SCALE = 100
    # 割合を 1 回押して動かす幅。細かい値は、値を押してキーボードで打つ。
    SLIDER_STEP = 5

    # 下の帯へ出す文。保存の結果や、打った値の誤りを入れる。行を押すか打つと消える。
    property message : String = ""

    def initialize
      @texts = {} of String => String
      @checks = {} of String => Bool
      @choices = {} of String => String
      @numbers = {} of String => Int32
      # 画面で何かを変えたか。
      @edited = false
      @press = {} of String => Proc(Int32, Nil)
      @type = {} of String => Proc(String, Nil)
      @rows = [] of Setting
    end

    # 画面で何かを変えたか。
    def edited? : Bool
      @edited
    end

    # キーボードで打った文字を受け取る。打てる行でなければ何もしない。
    def input(key : String, text : String) : Nil
      handler = @type[key]?
      return unless handler

      @message = ""
      handler.call(text)
    end

    # 行が押された。向きは -1（前、減らす）、0（切り替え、押す）、1（次、増やす）である。
    # 押せる行でなければ何もしない。
    def press(key : String, direction : Int32) : Nil
      handler = @press[key]?
      return unless handler

      @message = ""
      handler.call(direction)
    end

    # 整数として読めない値を打たれたときに、下の帯へ出す文。アプリの言語で出すには上書きする。
    private def invalid_integer(label : String, value : String) : String
      "#{label}: not an integer: #{value}"
    end

    # 数値として読めない値を打たれたときに、下の帯へ出す文。アプリの言語で出すには上書きする。
    private def invalid_number(label : String, value : String) : String
      "#{label}: not a number: #{value}"
    end

    # 値を変えたときに呼ぶ。押すたびに保存する流れでは、上書きして設定を書く。
    private def touch : Nil
      @edited = true
    end

    # 変更が無い状態へ戻す。設定を読み直したときと、保存したときに呼ぶ。
    private def settle : Nil
      @edited = false
    end

    # 行と、行に登録した処理を捨てる。タブを組み立て直す前に呼ぶ。
    private def clear_rows : Nil
      @press.clear
      @type.clear
      @rows = [] of Setting
    end

    # 以降は行を作る小道具である。作った行は、今組み立てているタブへ入る。

    private def tab(key : String, label : String, &) : SettingsTab
      @rows = [] of Setting
      yield
      SettingsTab.new(key, label, @rows)
    end

    private def heading(label : String) : Nil
      @rows << Setting.new("", label, SettingKind::Heading)
    end

    private def note(text : String) : Nil
      @rows << Setting.new("", text, SettingKind::Note)
    end

    # 長い文を、枠の中で送って読む欄。
    private def document(text : String) : Nil
      @rows << Setting.new("", text, SettingKind::Document)
    end

    private def check(key : String, label : String) : Nil
      @rows << Setting.new(key, label, SettingKind::Toggle, on: @checks[key]? || false)
      @press[key] = ->(_direction : Int32) do
        @checks[key] = !(@checks[key]? || false)
        touch
      end
    end

    # 候補から選ぶ行。shown があれば、候補を画面に出す文言へ直す。押せない行は、今の値だけを出す。
    private def choice(
      key : String, label : String, items : Array(String), shown : Proc(String, String)? = nil,
      enabled : Bool = true, on_change : Proc(Nil)? = nil,
    ) : Nil
      # 候補に無い値が入っていたら、先頭の候補を出す。selected が返す値と、画面に出す値を揃える。
      current = selected(key, items)
      value = shown ? shown.call(current) : current
      unless enabled
        @rows << Setting.new(key, label, SettingKind::Text, value: value)
        return
      end

      @rows << Setting.new(key, label, SettingKind::Choice, value: value)
      @press[key] = ->(direction : Int32) do
        index = items.index(selected(key, items)) || 0
        @choices[key] = items[(index + (direction.zero? ? 1 : direction)) % items.size]
        touch
        on_change.try(&.call)
      end
    end

    # 整数の行。左右のボタンで動かすほか、値を押すとキーボードで打てる。
    private def spin(key : String, label : String, min : Int32, max : Int32, step : Int32 = 1) : Nil
      # 値がまだ無ければ、下限を入れ物にも入れる。画面に出す値と、number_value が返す値を揃える。
      value = (@numbers[key] ||= min)
      @rows << Setting.new(key, label, SettingKind::Stepper, value: value.to_s, edit: value.to_s)
      @press[key] = ->(direction : Int32) do
        # 広い整数で計算してから範囲へ収める。上限が Int32 の端に近いと、足したところで桁あふれする。
        moved = (@numbers[key]? || min).to_i64 + direction.to_i64 * step
        @numbers[key] = moved.clamp(min.to_i64, max.to_i64).to_i
        touch
      end
      @type[key] = ->(text : String) do
        typed = text.strip.to_i?
        if typed
          @numbers[key] = typed.clamp(min, max)
          touch
        else
          @message = invalid_integer(label, text)
        end
      end
    end

    # 範囲で渡す形。終端を含まない範囲（0...10）では、終端の 1 つ手前を上限にする。
    private def spin(key : String, label : String, range : Range(Int32, Int32), step : Int32 = 1) : Nil
      spin(key, label, range.begin, range.excludes_end? ? range.end - 1 : range.end, step)
    end

    # 0.0〜1.0 の割合の行。
    private def slider(key : String, label : String) : Nil
      shown = sprintf("%.2f", (@numbers[key]? || 0).to_f / SLIDER_SCALE)
      @rows << Setting.new(key, label, SettingKind::Stepper, value: shown, edit: shown)
      @press[key] = ->(direction : Int32) do
        @numbers[key] = ((@numbers[key]? || 0) + direction * SLIDER_STEP).clamp(0, SLIDER_SCALE)
        touch
      end
      @type[key] = ->(text : String) do
        typed = text.strip.to_f64?
        if typed && typed.finite?
          # 整数へ直す前に範囲へ収める。大きな値をそのまま直すと、桁あふれで例外になる。
          @numbers[key] = ratio(typed)
          touch
        else
          @message = invalid_number(label, text)
        end
      end
    end

    # 文字を打つ行。numeric なら、数値として読めない入力は受け取らずに知らせる。
    # blank は、numeric の欄を空にしてよいかを表す。
    private def entry(
      key : String, label : String, enabled : Bool = true, numeric : Bool = false, blank : Bool = false,
      multiline : Bool = false,
    ) : Nil
      value = @texts[key]? || ""
      @rows << Setting.new(key, label, SettingKind::Text, value: value, edit: enabled ? value : nil, multiline: multiline)
      return unless enabled

      @type[key] = ->(text : String) do
        if numeric && !(blank && text.strip.empty?) && !finite?(text)
          @message = invalid_number(label, text)
        else
          @texts[key] = text
          touch
        end
      end
    end

    private def button(key : String, label : String, enabled : Bool = true, &block : -> Nil) : Nil
      @rows << Setting.new(key, label, SettingKind::Button, on: enabled)
      @press[key] = ->(_direction : Int32) { block.call } if enabled
    end

    # 以降は、入れ物から値を読む小道具である。

    private def finite?(text : String) : Bool
      text.strip.to_f64?.try(&.finite?) || false
    end

    # 0.0〜1.0 の割合を、目盛りの値へ直す。
    private def ratio(value : Float64) : Int32
      (value.clamp(0.0, 1.0) * SLIDER_SCALE).round.to_i
    end

    private def checked?(key : String) : Bool
      @checks[key]? || false
    end

    private def text(key : String) : String
      @texts[key]? || ""
    end

    private def trimmed(key : String) : String
      text(key).strip
    end

    private def number_value(key : String) : Int32
      @numbers[key]? || 0
    end

    # 選んでいる候補。候補に無い値が入っていたら、先頭の候補を返す。
    private def selected(key : String, items : Array(String)) : String
      value = @choices[key]?
      value && items.includes?(value) ? value : items.first
    end
  end
end
