require "./canvas"
require "./text"
require "./theme"

module OvrOverlaykit
  # 良し悪しの色分け。状態を表す字と印に付ける。
  #
  # アプリは自分の状態をこの 6 つへ割り当てる。色そのものは Theme の役割が決める。
  enum Tone
    # 良し悪しを付けない本文。
    Text
    # 補足と、働いていないが困らない状態。
    Muted
    # 進んでいる途中など、目を引きたい状態。
    Accent
    # 働いている。
    Ok
    # 働いているが、利用者が知っておくべきことがある。
    Warn
    # 働いていない。
    Ng
  end

  # 部品の描き方。ボタン、入と切、値を動かすボタン、タブ、枠を、Theme の値で描く。
  #
  # 描くのは見た目だけである。位置と大きさは呼ぶ側が決め、押せる場所（Hit）も呼ぶ側が作る。
  # 押せる範囲は見た目より広く取りたいことが多く、その広げ方は画面の並べ方で変わるためである。
  #
  # 別のデザインシステムを当てるときは、このクラスを継いで、形の違う部品のメソッドだけを書き換える。
  # 色と寸法だけを変えるなら、Theme を差し替えれば足りる。
  #
  # 字は、渡した枠に収まるように小さくし、それでも収まらなければ末尾を切る（Text.fit）。
  # 訳した言語で文言が伸びても、隣の部品に重ならない。
  class Widgets
    getter theme : Theme

    # 余白と縁の太さの、既定の値。今は Theme::Components が持つ（label_pad、arrow_pad、text_box_border、text_box_pad）。
    # 部品はテーマの値を読むので、変えるときはテーマを差し替える。ここの定数は、前の版を使うコードのために残してある。
    LABEL_PAD       =  8.0
    ARROW_PAD       =  4.0
    TEXT_BOX_BORDER =  1.0
    TEXT_BOX_PAD    = 10.0

    def initialize(@theme : Theme = Theme.default)
    end

    # 良し悪しの色。
    def color(tone : Tone) : Color
      roles = @theme.roles
      case tone
      in .text?   then roles.text
      in .muted?  then roles.muted
      in .accent? then roles.accent
      in .ok?     then roles.ok
      in .warn?   then roles.warn
      in .ng?     then roles.ng
      end
    end

    # 情報をまとめる枠。
    def panel(canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64) : Nil
      canvas.fill_rect(x, y, width, height, @theme.roles.panel, radius: @theme.components.panel_radius)
    end

    # 良し悪しを表す丸い印。x と y は印の中心である。
    def status_dot(canvas : Canvas, x : Float64, y : Float64, tone : Tone, size : Float64 = 12.0) : Nil
      canvas.fill_rect(x - size / 2, y - size / 2, size, size, color(tone), radius: size / 2)
    end

    # ボタン。押せるものは縁を強調の色にし、押せないものは縁と字の色を落とす。
    #
    # primary は、今押すべきボタンを強調の色で塗る。保存していない変更があるときの保存のボタンなどに使う。
    # 押せないボタンは、primary を渡しても塗らない。
    def button(
      canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String,
      enabled : Bool = true, primary : Bool = false, size : Float64 = @theme.type.body,
    ) : Nil
      roles = @theme.roles
      parts = @theme.components
      filled = primary && enabled
      canvas.fill_rect(x, y, width, height, filled ? roles.filled_accent : roles.control, radius: parts.control_radius)
      canvas.stroke_rect(x, y, width, height, enabled ? roles.accent : roles.line, radius: parts.control_radius, line: parts.control_border)
      ink = filled ? roles.filled_accent_text : (enabled ? roles.text : roles.muted)
      label(canvas, x, y, width, height, label, size, ink, bold: filled)
    end

    # 取り消せない操作のボタン。縁を、取り消せない操作の色にする。
    #
    # 2 回押しで確かめる使い方を想定している。1 回目を押したあとは armed を真にして描く。
    # 全体をその色で塗り、文言は「もう一度押すと実行」のような確認へ替える。
    # 確認の文言は長いので、既定では小さい字（armed_size）で描く。幅の広いボタンでは、size と同じ値を渡して揃えられる。
    def danger_button(
      canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String,
      armed : Bool = false, enabled : Bool = true,
      size : Float64 = @theme.type.body, armed_size : Float64 = @theme.type.small,
    ) : Nil
      roles = @theme.roles
      parts = @theme.components
      canvas.fill_rect(x, y, width, height, armed ? roles.danger : roles.control, radius: parts.control_radius)
      canvas.stroke_rect(x, y, width, height, enabled ? roles.danger : roles.line, radius: parts.control_radius, line: parts.control_border)
      label(canvas, x, y, width, height, label, armed ? armed_size : size, enabled ? roles.text : roles.muted, bold: armed)
    end

    # 入と切。入のときは「働いている」の色で塗り、切のときは押せる部品の地のままにする。
    # label には「入」「切」のような、今の状態を表す文言を渡す。
    def toggle(
      canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, on : Bool, label : String,
      size : Float64 = @theme.type.body,
    ) : Nil
      roles = @theme.roles
      canvas.fill_rect(x, y, width, height, on ? roles.ok : roles.control, radius: height / 2)
      label(canvas, x, y, width, height, label, size, on ? roles.background : roles.muted, bold: true)
    end

    # 値を前後へ動かすボタンの片方。label には「−」「+」「<」「>」のような記号を渡す。
    # 端まで来て動かせないときは、enabled を偽にして色を落とす。
    def arrow(
      canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String,
      enabled : Bool = true, size : Float64 = @theme.type.heading,
    ) : Nil
      roles = @theme.roles
      canvas.fill_rect(x, y, width, height, roles.control, radius: @theme.components.control_radius)
      symbol(canvas, x, y, width, height, label, size, enabled ? roles.accent : roles.muted)
    end

    # 値を動かすボタンの記号を、枠の真ん中に描く。既定では、渡された字をそのまま太字で描く。
    #
    # 記号をアイコンで描くデザインシステムは、ここを書き換える。
    # 設定画面は「−」「+」「<」「>」「◀」「▶」「▲」「▼」を渡すので、その字から描くアイコンを選べる。
    def symbol(
      canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String,
      size : Float64, color : Color,
    ) : Nil
      label(canvas, x, y, width, height, label, size, color, bold: true, padding: @theme.components.arrow_pad)
    end

    # 値を前後へ動かす部品。左から、戻すボタン、値、進めるボタンを並べる。
    #
    # x は部品の左端で、全体の幅は arrow_width * 2 + value_width になる。
    # 数値には {"−", "+"}、候補の並びを移るものには {"<", ">"} のように、動きに合う記号を渡す。
    # 3 つの左端（戻すボタン、値、進めるボタン）を返す。呼ぶ側は、これを使って押せる場所を作る。
    def stepper(
      canvas : Canvas, x : Float64, y : Float64, height : Float64, value : String,
      arrow_width : Float64, value_width : Float64, labels : {String, String} = {"−", "+"},
      arrow_size : Float64 = @theme.type.heading,
    ) : {Float64, Float64, Float64}
      value_x = x + arrow_width
      next_x = value_x + value_width
      arrow(canvas, x, y, arrow_width, height, labels[0], size: arrow_size)
      label(canvas, value_x, y, value_width, height, value, @theme.type.body, @theme.roles.text)
      arrow(canvas, next_x, y, arrow_width, height, labels[1], size: arrow_size)
      {x, value_x, next_x}
    end

    # タブ。選んでいるものは強調の色で塗り、字を地の色の太字にする。
    def tab(
      canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String, selected : Bool,
      size : Float64 = @theme.type.body, padding : Float64 = @theme.components.label_pad,
    ) : Nil
      roles = @theme.roles
      canvas.fill_rect(x, y, width, height, selected ? roles.filled_accent : roles.panel, radius: @theme.components.tab_radius)
      Text.draw_fitted(
        canvas, x + width / 2, y + height / 2, label, size, selected ? roles.filled_accent_text : roles.text,
        Math.max(width - padding * 2, 0.0), bold: selected, align: Align::Center)
    end

    # 文字を打つ欄。値を左に寄せて出す。打てない欄は、字の色を落とす。
    def text_box(
      canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, value : String,
      enabled : Bool = true, size : Float64 = @theme.type.body,
    ) : Nil
      roles = @theme.roles
      parts = @theme.components
      canvas.fill_rect(x, y, width, height, roles.panel, radius: parts.control_radius)
      canvas.stroke_rect(x, y, width, height, roles.line, radius: parts.control_radius, line: parts.text_box_border)
      Text.draw_fitted(
        canvas, x + parts.text_box_pad, y + height / 2, value, size, enabled ? roles.text : roles.muted,
        Math.max(width - parts.text_box_pad * 2, 0.0))
    end

    # 文言を小さくせずに収めるのに要る、部品の幅。配置（Layout.fixed）へ渡して、部品の幅を文言から決める。
    #
    # ボタン、入と切、タブのように、文言を真ん中に置く部品に使える。padding は、その部品へ渡す値と同じにする。
    def label_width(
      canvas : Canvas, label : String, size : Float64 = @theme.type.body, bold : Bool = false,
      padding : Float64 = @theme.components.label_pad,
    ) : Float64
      canvas.text_width(label, size, bold) + padding * 2
    end

    # 押せる部品の高さ。配置で行の高さを決めるのに使う。
    def control_height : Float64
      @theme.components.control_height
    end

    # 部品の真ん中に、枠へ収めた文言を描く。
    private def label(
      canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, text : String,
      size : Float64, color : Color, bold : Bool = false, padding : Float64 = @theme.components.label_pad,
    ) : Nil
      Text.draw_fitted(
        canvas, x + width / 2, y + height / 2, text, size, color, Math.max(width - padding * 2, 0.0),
        bold: bold, align: Align::Center)
    end
  end
end
