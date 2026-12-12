require "../canvas"
require "../hit"
require "../layout"
require "../text"
require "../theme"
require "../widgets"
require "./models"

module OvrOverlaykit
  # 画面の片側の列に置く設定。
  #
  # 上に同じ幅のタブが並び、その下に項目の行が続く。行は入と切、数値の増減、候補の切り替えの 3 種類で、
  # 押すたびにすぐ反映する使い方に向く。下書きにして保存する形は SettingsPage が持つ。
  # 何を並べるか（SettingsTab と Setting）はアプリが決め、ここは並べ方と押せる場所だけを決める。
  #
  # 描くだけで、押されたあとの状態は持たない。どのタブを出すかは、呼ぶ側が渡す。
  # 押せる場所の action は Action の綴り（set、tab）で返す。入と切の行は、向きを 0 にする。
  #
  # 行の数は枚に分けない。列に入る数だけを渡す。render と rows は最後の行の下端を返すので、
  # アプリに固有の枠（状態の一覧、確認つきのボタンなど）は、その下へアプリが描く。
  # 画面のもう片側の列と、列より上の題も、アプリが描く。
  #
  # 寸法は Style にまとめてある。アプリは今の画面の値を渡して、見た目を保ったまま差し替えられる。
  class SettingsColumn
    # 列の寸法。area は、タブの上端から列の下端までの四角である。行を並べるのに使うのは、左端と上端と幅である。
    #
    # 既定の値は、1024×640 の画面の右側に取った列に合わせてある。
    record Style,
      area : Rect = Rect.new(424.0, 80.0, 576.0, 536.0),
      # タブの高さ、隣のタブとの間に空ける幅の半分、名前の左右に取る余白。
      tab_h : Float64 = 52.0,
      tab_inset : Float64 = 2.0,
      tab_pad : Float64 = 6.0,
      # タブの下端から、最初の行までの空き。
      content_gap : Float64 = 16.0,
      # 行の高さ。行の下端に区切りの線を引く。
      row_h : Float64 = 54.0,
      # 見出しの行の高さ。
      heading_h : Float64 = 40.0,
      # 項目名の左に取る余白と、項目名と右の部品の間に空ける幅。
      label_inset : Float64 = 8.0,
      label_gap : Float64 = 12.0,
      # 右の部品の高さと、列の右端から空ける幅。
      control_h : Float64 = 42.0,
      control_inset : Float64 = 4.0,
      # 入と切の表示の幅。
      toggle_w : Float64 = 104.0,
      # 値を前後へ動かすボタンの幅、その間に出す値の幅、値の左右に取る余白。
      arrow_w : Float64 = 48.0,
      value_w : Float64 = 168.0,
      value_pad : Float64 = 4.0,
      # 数値を動かすボタンと、候補を移るボタンの記号。
      stepper_labels : {String, String} = {"−", "+"},
      choice_labels : {String, String} = {"◀", "▶"},
      # 文言を枠へ収めるときに残す余裕（Text.fit の margin）。
      fit_margin : Float64 = Text::FIT_MARGIN

    getter style : Style

    @widgets : Widgets
    @theme : Theme

    # widgets を省くと、theme から作る。theme を省くと、widgets が持つテーマを使う。
    # 列が描く字と、部品が描く字を、同じテーマに揃えるためである。
    # toggle_label は、入と切の表示に出す文言を返す。言語が途中で替わってもよいよう、描くたびに呼ぶ。
    def initialize(
      widgets : Widgets? = nil, theme : Theme? = nil, @style : Style = Style.new,
      @toggle_label : Proc(Bool, String) = ->(on : Bool) { on ? "ON" : "OFF" },
    )
      @theme = theme || widgets.try(&.theme) || Theme.default
      @widgets = widgets || Widgets.new(@theme)
    end

    # タブと、開いているタブの行を描き、押せる場所を hits へ足す。最後の行の下端を返す。
    #
    # tab は開くタブの名前である。無いか、その名前のタブが無ければ、先頭のタブを開く。
    def render(canvas : Canvas, hits : Array(Hit), tabs : Array(SettingsTab), tab : String? = nil) : Float64
      current = tabs.find { |candidate| candidate.key == tab } || tabs.first?
      return rows_top unless current

      self.tabs(canvas, hits, tabs, current.key)
      rows(canvas, hits, current.settings)
    end

    # タブを同じ幅で並べ、押せる場所を hits へ足す。
    #
    # 幅は整数へ切り捨てる。端数があると、隣り合うタブの押せる場所が丸めの誤差で重なる。
    # 押せる場所は、タブの間の空きも含めて取る。
    def tabs(canvas : Canvas, hits : Array(Hit), tabs : Array(SettingsTab), current : String?) : Nil
      return if tabs.empty?

      cell = (@style.area.w / tabs.size).floor
      top = @style.area.y
      tabs.each_with_index do |tab, index|
        x = @style.area.x + index * cell
        inset = @style.tab_inset
        @widgets.tab(canvas, x + inset, top, cell - inset * 2, @style.tab_h, tab.label, tab.key == current, padding: @style.tab_pad)
        hits << Hit.new(x, top, cell, @style.tab_h, Action.tab(tab.key))
      end
    end

    # 行を top から下へ並べ、押せる場所を hits へ足す。最後の行の下端を返す。
    #
    # 描くのは入と切（Toggle）、数値の増減（Stepper）、候補の切り替え（Choice）、見出し（Heading）である。
    # ほかの種類の項目は、項目名だけの行になる。
    def rows(canvas : Canvas, hits : Array(Hit), settings : Array(Setting), top : Float64 = rows_top) : Float64
      y = top
      settings.each do |setting|
        if setting.kind.heading?
          heading(canvas, setting, y)
          y += @style.heading_h
        else
          row(canvas, hits, setting, y)
          y += @style.row_h
        end
      end
      y
    end

    # 最初の行の上端。
    def rows_top : Float64
      @style.area.y + @style.tab_h + @style.content_gap
    end

    private def left : Float64
      @style.area.x
    end

    private def width : Float64
      @style.area.w
    end

    private def roles : Theme::Roles
      @theme.roles
    end

    private def body : Float64
      @theme.type.body
    end

    private def separator(canvas : Canvas, y : Float64) : Nil
      canvas.line(left, y, left + width, y, roles.line, 1.0)
    end

    private def fitted(
      canvas : Canvas, x : Float64, y : Float64, text : String, width : Float64, align : Align = Align::Left,
    ) : Nil
      label, size = Text.fit(canvas, text, body, width, margin: @style.fit_margin)
      canvas.text(x, y, label, size, roles.text, align: align)
    end

    private def heading(canvas : Canvas, setting : Setting, top : Float64) : Nil
      height = @style.heading_h
      canvas.text(left + @style.label_inset, top + height / 2, setting.label, @theme.type.heading, roles.text, bold: true)
      separator(canvas, top + height)
    end

    private def row(canvas : Canvas, hits : Array(Hit), setting : Setting, top : Float64) : Nil
      center = top + @style.row_h / 2
      separator(canvas, top + @style.row_h)
      right = left + width - @style.control_inset
      control_top = center - @style.control_h / 2
      # 項目名は右の部品の左端までに収める。
      controls_w = case setting.kind
                   when .toggle?            then @style.toggle_w
                   when .stepper?, .choice? then @style.arrow_w * 2 + @style.value_w
                   else                          0.0
                   end
      label_x = left + @style.label_inset
      fitted(canvas, label_x, center, setting.label, right - controls_w - @style.label_gap - label_x)

      case setting.kind
      when .toggle?
        x = right - @style.toggle_w
        @widgets.toggle(canvas, x, control_top, @style.toggle_w, @style.control_h, setting.on, @toggle_label.call(setting.on))
        hits << Hit.new(x, control_top, @style.toggle_w, @style.control_h, Action.set(setting.key, 0))
      when .stepper?, .choice?
        next_x = right - @style.arrow_w
        value_x = next_x - @style.value_w
        previous_x = value_x - @style.arrow_w
        less, more = setting.kind.choice? ? @style.choice_labels : @style.stepper_labels
        @widgets.arrow(canvas, previous_x, control_top, @style.arrow_w, @style.control_h, less, size: body)
        @widgets.arrow(canvas, next_x, control_top, @style.arrow_w, @style.control_h, more, size: body)
        fitted(canvas, value_x + @style.value_w / 2, center, setting.value, @style.value_w - @style.value_pad * 2, Align::Center)
        hits << Hit.new(previous_x, control_top, @style.arrow_w, @style.control_h, Action.set(setting.key, -1))
        hits << Hit.new(next_x, control_top, @style.arrow_w, @style.control_h, Action.set(setting.key, 1))
      end
    end
  end
end
