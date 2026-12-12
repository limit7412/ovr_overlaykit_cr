require "../canvas"
require "../hit"
require "../layout"
require "../text"
require "../theme"
require "../widgets"
require "./models"
require "./scroll"

module OvrOverlaykit
  # 全面を使う設定のページ。
  #
  # 上にタブが並び、タブの中は見出しで項目をまとめ、下の帯に保存などのボタンを置く。
  # 1 画面に収まらないタブは枚に分け、下の帯のボタンで送る。
  # 何を並べるか（SettingsTab と Setting）はアプリが決め、ここは並べ方と押せる場所だけを決める。
  #
  # 描くだけで、押されたあとの状態は持たない。どのタブの何枚目を出すかは、呼ぶ側が渡す。
  # 押せる場所の action は Action の綴り（set、tab、edit、scroll、inner）で返す。
  #
  # 寸法は Style にまとめてある。アプリは今の画面の値を渡して、見た目を保ったまま差し替えられる。
  # ページの題や戻るボタンのような、タブより上のものはアプリが描く。
  class SettingsPage
    include Scrollable

    # ページの寸法。area は、タブの上端から下の帯の下端までの四角である。
    #
    # 既定の値は、1024×640 の画面に合わせてある。
    record Style,
      area : Rect = Rect.new(24.0, 80.0, 976.0, 536.0),
      # タブの高さ、間隔、名前の左右に取る余白（幅が足りるときと、足りないとき）。
      tab_h : Float64 = 42.0,
      tab_gap : Float64 = 6.0,
      tab_pad : Float64 = 10.0,
      tab_pad_tight : Float64 = 4.0,
      # タブの下端から、最初の行までの空き。
      content_gap : Float64 = 12.0,
      # 行の高さと間隔。押せる範囲は行の高さいっぱいに取る。
      row_h : Float64 = 46.0,
      row_gap : Float64 = 6.0,
      # 見出しの行の高さ。
      heading_h : Float64 = 34.0,
      # 説明の文の 1 行の高さと、上下の余白。
      note_line_h : Float64 = 24.0,
      note_pad : Float64 = 4.0,
      # 中で送れる欄。文の上下左右の余白、右端に置く送りのボタンの幅と高さ、欄に最低限出す行数、つまみの高さの下限。
      document_pad : Float64 = 10.0,
      document_bar_w : Float64 = 48.0,
      document_button_h : Float64 = 44.0,
      document_min_lines : Int32 = 5,
      document_thumb_min : Float64 = 24.0,
      # 行の右に置く部品の高さ。
      control_h : Float64 = 38.0,
      # 入と切の表示の幅。
      toggle_w : Float64 = 104.0,
      # 値を前後へ動かすボタンの幅と、その間に出す値の幅。候補は文言が長いので広く取る。
      arrow_w : Float64 = 56.0,
      value_w : Float64 = 132.0,
      choice_value_w : Float64 = 300.0,
      # 文字を打つ欄の幅。上書きの行は、チェックの分だけ狭くする。
      text_w : Float64 = 440.0,
      optional_text_w : Float64 = 300.0,
      optional_pill_w : Float64 = 84.0,
      # 下の帯の高さと、行との間隔。枚を送るボタンの幅と、何枚目かを出す幅。
      footer_h : Float64 = 44.0,
      footer_gap : Float64 = 8.0,
      pager_w : Float64 = 52.0,
      pager_text_w : Float64 = 64.0,
      # 数値を動かすボタン、候補を移るボタン、枚を送るボタン、欄を送るボタンの記号。
      stepper_labels : {String, String} = {"−", "+"},
      choice_labels : {String, String} = {"<", ">"},
      pager_labels : {String, String} = {"<", ">"},
      document_labels : {String, String} = {"▲", "▼"},
      # 文言を枠へ収めるときに残す余裕（Text.fit の margin）。
      fit_margin : Float64 = 1.0

    getter style : Style

    # 直前の render で描いた、中で送れる欄の様子。欄を描かなかったときは nil である。
    getter scroll_state : ScrollState?
    getter scroll_area : ScrollArea?
    getter scroll_track : ScrollTrack?

    @widgets : Widgets
    @theme : Theme

    # widgets を省くと、theme から作る。theme を省くと、widgets が持つテーマを使う。
    # ページが描く字と、部品が描く字を、同じテーマに揃えるためである。
    # 形を差し替えた Widgets を渡すときは、widgets だけを渡せば足りる。
    # toggle_label は、入と切の表示に出す文言を返す。言語が途中で替わってもよいよう、描くたびに呼ぶ。
    def initialize(
      widgets : Widgets? = nil, theme : Theme? = nil, @style : Style = Style.new,
      @toggle_label : Proc(Bool, String) = ->(on : Bool) { on ? "ON" : "OFF" },
    )
      @theme = theme || widgets.try(&.theme) || Theme.default
      @widgets = widgets || Widgets.new(@theme)
    end

    # ページを描き、押せる場所を hits へ足す。
    #
    # tab は開くタブの名前である。無いか、その名前のタブが無ければ、先頭のタブを開く。
    # sheet はそのタブの何枚目を出すか（0 から）、inner は中で送れる欄の何行目から出すか（0 から）である。
    # notice は呼ぶ側が下の帯へ出す文（保存せずに戻ろうとしたときなど）で、帯の文より先に、注意の色で出す。
    def render(
      canvas : Canvas, hits : Array(Hit), tabs : Array(SettingsTab), bar : SettingsBar = SettingsBar.new,
      tab : String? = nil, sheet : Int32 = 0, notice : String = "", inner : Int32 = 0,
    ) : Nil
      forget
      current = tabs.find { |candidate| candidate.key == tab } || tabs.first?
      return unless current

      tab_row(canvas, hits, tabs, current)

      sheets = paginate(canvas, current.settings)
      index = sheet.clamp(0, Math.max(sheets.size - 1, 0))
      y = content_top
      (sheets[index]? || [] of Placed).each do |placed|
        setting = placed.setting
        case setting.kind
        when .heading?
          canvas.text(left + 4.0, y + @style.heading_h / 2 + 4.0, setting.label, small, roles.muted, bold: true)
        when .note?
          placed.lines.each_with_index do |line, number|
            canvas.text(left + 4.0, y + @style.note_pad + @style.note_line_h * (number + 0.5), line, small, roles.muted)
          end
        when .document?
          document(canvas, hits, placed, y, inner)
        else
          setting_row(canvas, hits, setting, y)
        end
        y += placed.height + @style.row_gap
      end

      footer(canvas, hits, bar, index, sheets.size, notice)
    end

    # 直前に描いた欄の様子を捨てる。設定のページを描かない画面へ替えたときに呼ぶ。
    def forget : Nil
      @scroll_state = nil
      @scroll_area = nil
      @scroll_track = nil
    end

    # タブの中が何枚に分かれるか。tab の決め方は render と同じである。
    def sheet_count(canvas : Canvas, tabs : Array(SettingsTab), tab : String? = nil) : Int32
      current = tabs.find { |candidate| candidate.key == tab } || tabs.first?
      current ? paginate(canvas, current.settings).size : 0
    end

    # 下の帯の上端。
    def footer_top : Float64
      @style.area.bottom - @style.footer_h
    end

    # 行を置ける下端。枚に分ける処理は、ここまでに収める。
    def content_bottom : Float64
      footer_top - @style.footer_gap
    end

    # 最初の行の上端。
    def content_top : Float64
      @style.area.y + @style.tab_h + @style.content_gap
    end

    # 枚を送る部品を、下の帯の x の位置へ描く。前へ送るボタン、何枚目か、次へ送るボタンが並ぶ。
    # 部品の右端を返す。設定のほかに枚で送るページ（長い本文など）でも、同じ見た目で使える。
    def pager(canvas : Canvas, hits : Array(Hit), x : Float64, index : Int32, sheets : Int32) : Float64
      pager_button(canvas, hits, x, @style.pager_labels[0], index > 0 ? index - 1 : nil)
      x += @style.pager_w
      canvas.text(
        x + @style.pager_text_w / 2, footer_top + @style.footer_h / 2, "#{index + 1} / #{sheets}", small, roles.text,
        align: Align::Center)
      x += @style.pager_text_w
      pager_button(canvas, hits, x, @style.pager_labels[1], index < sheets - 1 ? index + 1 : nil)
      x + @style.pager_w
    end

    private def roles : Theme::Roles
      @theme.roles
    end

    private def body : Float64
      @theme.type.body
    end

    private def small : Float64
      @theme.type.small
    end

    private def left : Float64
      @style.area.x
    end

    private def width : Float64
      @style.area.w
    end

    private def fit(canvas : Canvas, text : String, size : Float64, width : Float64) : {String, Float64}
      Text.fit(canvas, text, size, width, margin: @style.fit_margin)
    end

    # 置き場所を決めた 1 行。lines は、説明の文を折り返した結果である。
    private record Placed, setting : Setting, height : Float64, lines : Array(String)

    # 中で送れる欄に最低限要る高さ。
    private def document_least : Float64
      @style.document_min_lines * @style.note_line_h + @style.document_pad * 2
    end

    # 行を、1 画面に収まる枚数へ分ける。
    #
    # 見出しは、続く行と同じ枚へ置く。見出しだけが枚の最後に残ると、何の見出しか分からない。
    private def paginate(canvas : Canvas, settings : Array(Setting)) : Array(Array(Placed))
      limit = content_bottom
      sheets = [[] of Placed]
      y = content_top
      settings.each_with_index do |setting, position|
        if setting.kind.note?
          # 長い文は、枚をまたいで続ける。1 枚に収まらない文も、すべての行を出す。
          lines = Text.wrap(canvas, setting.label, small, width - 8.0)
          # 読んだ位置を進めていく。残りを毎回写し取ると、長い文で行数の二乗の手間がかかる。
          taken_until = 0
          while taken_until < lines.size
            room = ((limit - y - @style.note_pad * 2) / @style.note_line_h).floor.to_i
            if room < 1 && !sheets.last.empty?
              sheets << [] of Placed
              y = content_top
              next
            end
            taken = lines[taken_until, Math.max(room, 1)]
            taken_until += taken.size
            placed = Placed.new(setting, taken.size * @style.note_line_h + @style.note_pad * 2, taken)
            sheets.last << placed
            y += placed.height + @style.row_gap
          end
          next
        end

        if setting.kind.document?
          # 欄は、枚の残りの高さをすべて使う。最低限の行数が入らなければ、次の枚へ送る。
          if limit - y < document_least && !sheets.last.empty?
            sheets << [] of Placed
            y = content_top
          end
          height = Math.max(limit - y, document_least)
          lines = Text.wrap(canvas, setting.label, small, width - @style.document_bar_w - @style.document_pad * 3)
          sheets.last << Placed.new(setting, height, lines)
          y += height + @style.row_gap
          next
        end

        placed = Placed.new(setting, setting.kind.heading? ? @style.heading_h : @style.row_h, [] of String)
        needed = placed.height
        if setting.kind.heading?
          # 続く行が中で送れる欄なら、欄に最低限要る高さまで見る。
          following = settings[position + 1]?.try(&.kind.document?) ? document_least : @style.row_h
          needed += @style.row_gap + following
        end
        if y + needed > limit && !sheets.last.empty?
          sheets << [] of Placed
          y = content_top
        end
        sheets.last << placed
        y += placed.height + @style.row_gap
      end
      sheets
    end

    # 中で送れる欄。枠の中に文を行の単位で出し、右端のボタンで送る。
    #
    # 送る単位は行にする。行の途中で切れた字を描かずに済む。
    # ボタンは 1 回で、見えている行数より 1 行少なく送る。前の画面の最後の行が残り、続きを見失わない。
    private def document(canvas : Canvas, hits : Array(Hit), placed : Placed, y : Float64, inner : Int32) : Nil
      height = placed.height
      radius = @theme.components.control_radius
      pad = @style.document_pad
      bar_w = @style.document_bar_w
      line_h = @style.note_line_h
      canvas.fill_rect(left, y, width, height, roles.panel, radius: radius)
      canvas.stroke_rect(left, y, width, height, roles.line, radius: radius, line: 1.0)

      visible = Math.max(((height - pad * 2) / line_h).floor.to_i, 1)
      last = Math.max(placed.lines.size - visible, 0)
      first = inner.clamp(0, last)
      @scroll_state = ScrollState.new(first, last)
      @scroll_area = ScrollArea.new(left, y, width - bar_w - pad, height, line_h)
      placed.lines[first, visible].each_with_index do |line, number|
        canvas.text(left + pad + 4.0, y + pad + line_h * (number + 0.5), line, small, roles.text)
      end
      return if last.zero?

      bar_x = left + width - bar_w - 4.0
      step = Math.max(visible - 1, 1)
      button_h = @style.document_button_h
      document_button(canvas, hits, bar_x, y + 4.0, @style.document_labels[0], first > 0 ? Math.max(first - step, 0) : nil)
      document_button(
        canvas, hits, bar_x, y + height - 4.0 - button_h, @style.document_labels[1],
        first < last ? Math.min(first + step, last) : nil)

      # つまみ。全体のうち、今見えている範囲を表す。押しても何も起きないが、トリガーで掴んで動かせる。
      track_top = y + 4.0 + button_h + 6.0
      track_h = height - (4.0 + button_h + 6.0) * 2
      return if track_h < @style.document_thumb_min

      track_x = bar_x + bar_w / 2 - 3.0
      canvas.fill_rect(track_x, track_top, 6.0, track_h, roles.control, radius: 3.0)
      thumb_h = Math.max(track_h * visible / placed.lines.size, @style.document_thumb_min)
      thumb_top = track_top + (track_h - thumb_h) * first / last
      canvas.fill_rect(track_x, thumb_top, 6.0, thumb_h, roles.accent, radius: 3.0)
      @scroll_track = ScrollTrack.new(bar_x, track_top, bar_w, track_h, thumb_top, thumb_h)
    end

    private def document_button(canvas : Canvas, hits : Array(Hit), x : Float64, y : Float64, label : String, target : Int32?) : Nil
      @widgets.arrow(canvas, x, y, @style.document_bar_w, @style.document_button_h, label, enabled: !target.nil?, size: small)
      hits << Hit.new(x, y, @style.document_bar_w, @style.document_button_h, Action.inner(target)) if target
    end

    # タブを横に並べる。
    #
    # 幅は名前の長さに合わせて配る。等分すると、タブが多いときに長い名前だけが切れる。
    # 並べて余った幅は均等に足し、足りないときは同じ割合で縮める。
    private def tab_row(canvas : Canvas, hits : Array(Hit), tabs : Array(SettingsTab), current : SettingsTab) : Nil
      available = width - @style.tab_gap * (tabs.size - 1)
      natural = tabs.map { |tab| canvas.text_width(tab.label, small, bold: true) + @style.tab_pad * 2 }
      total = natural.sum
      # 足りないときは、名前の左右の余白も詰める。
      pad = total <= available ? @style.tab_pad : @style.tab_pad_tight
      widths = if total <= available
                 extra = (available - total) / tabs.size
                 natural.map(&.+(extra))
               else
                 natural.map(&.*(available / total))
               end

      x = left
      top = @style.area.y
      tabs.each_with_index do |tab, index|
        tab_w = widths[index]
        @widgets.tab(canvas, x, top, tab_w, @style.tab_h, tab.label, tab.key == current.key, size: small, padding: pad / 2)
        hits << Hit.new(x, top, tab_w, @style.tab_h, Action.tab(tab.key))
        x += tab_w + @style.tab_gap
      end
    end

    # 下の帯。左に枚を送るボタン、右に保存などのボタン、その間に文を出す。
    private def footer(
      canvas : Canvas, hits : Array(Hit), bar : SettingsBar, index : Int32, sheets : Int32, notice : String,
    ) : Nil
      top = footer_top
      height = @style.footer_h
      start = left
      start = pager(canvas, hits, start, index, sheets) + 16.0 if sheets > 1

      right = @style.area.right
      bar.buttons.reverse_each do |button|
        button_w = (canvas.text_width(button.label, body) + 36.0).clamp(120.0, 300.0)
        x = right - button_w
        # 保存していない変更がある間は、保存のボタンを目立たせる。
        primary = button.on && button.value == "primary" && bar.dirty
        @widgets.button(canvas, x, top, button_w, height, button.label, enabled: button.on, primary: primary)
        hits << Hit.new(x, top, button_w, height, Action.set(button.key, 0)) if button.on
        right = x - 12.0
      end

      message = notice.empty? ? bar.message : notice
      return if message.empty?

      text, size = fit(canvas, message.lines.first? || "", small, right - start - 8.0)
      canvas.text(start, top + height / 2, text, size, notice.empty? ? roles.text : roles.warn)
    end

    private def pager_button(canvas : Canvas, hits : Array(Hit), x : Float64, label : String, target : Int32?) : Nil
      @widgets.arrow(canvas, x, footer_top, @style.pager_w, @style.footer_h, label, enabled: !target.nil?)
      hits << Hit.new(x, footer_top, @style.pager_w, @style.footer_h, Action.scroll(target)) if target
    end

    private def setting_row(canvas : Canvas, hits : Array(Hit), setting : Setting, y : Float64) : Nil
      row_h = @style.row_h
      control_h = @style.control_h
      middle = y + row_h / 2
      right = @style.area.right - 12.0
      control_top = y + (row_h - control_h) / 2

      if setting.kind.button?
        button_row(canvas, hits, setting, y)
        return
      end

      # 行は枠で囲まず、下の線で区切る。
      divider = y + row_h + @style.row_gap / 2
      canvas.line(left, divider, left + width, divider, roles.line, 1.0)
      control_w = case setting.kind
                  when .toggle?   then @style.toggle_w
                  when .choice?   then @style.arrow_w * 2 + choice_value_width(canvas, setting)
                  when .text?     then @style.text_w
                  when .optional? then @style.optional_pill_w + 8.0 + @style.optional_text_w
                  else                 @style.arrow_w * 2 + @style.value_w
                  end
      text, size = fit(canvas, setting.label, body, width - 18.0 - control_w - 12.0 - 24.0)
      canvas.text(left + 18.0, middle, text, size, roles.text)

      case setting.kind
      when .toggle?
        pill(canvas, right - @style.toggle_w, control_top, @style.toggle_w, setting)
        # レーザーでは細かい場所を狙いにくい。行のどこを押しても切り替わるようにする。
        hits << Hit.new(left, y, width, row_h, Action.set(setting.key, 0))
      when .text?
        text_box(canvas, hits, setting, right - @style.text_w, y, @style.text_w)
        # 欄の外を押しても打てるようにする。行に押せる場所はほかに無い。
        hits << Hit.new(left, y, width - @style.text_w - 12.0, row_h, Action.edit(setting.key)) if setting.edit
      when .optional?
        box_x = right - @style.optional_text_w
        pill_x = box_x - 8.0 - @style.optional_pill_w
        pill(canvas, pill_x, control_top, @style.optional_pill_w, setting)
        hits << Hit.new(left, y, pill_x + @style.optional_pill_w - left, row_h, Action.set(setting.key, 0))
        text_box(canvas, hits, setting, box_x, y, @style.optional_text_w)
      else
        stepper(canvas, hits, setting, y)
      end
    end

    # 候補の値に取る幅。
    #
    # 候補の文言は長いものがある。行の名前が短ければ、その分だけ値の欄を広げて、文言を切らずに出す。
    private def choice_value_width(canvas : Canvas, setting : Setting) : Float64
      wanted = canvas.text_width(setting.value, body) + 24.0
      label = canvas.text_width(setting.label, body)
      room = width - 18.0 - label - 24.0 - 12.0 - @style.arrow_w * 2
      Math.max(@style.choice_value_w, Math.min(wanted, room))
    end

    # 入と切の表示。
    private def pill(canvas : Canvas, x : Float64, y : Float64, pill_w : Float64, setting : Setting) : Nil
      @widgets.toggle(canvas, x, y, pill_w, @style.control_h, setting.on, @toggle_label.call(setting.on))
    end

    # 文字を打つ欄。押すとキーボードが出る。
    private def text_box(canvas : Canvas, hits : Array(Hit), setting : Setting, x : Float64, y : Float64, box_w : Float64) : Nil
      top = y + (@style.row_h - @style.control_h) / 2
      # 複数行の値は、1 行へつないで出す。欄は 1 行ぶんしか無い。打てない欄は色が落ちる。
      @widgets.text_box(canvas, x, top, box_w, @style.control_h, setting.value.lines.join(" / "), enabled: !setting.edit.nil?)
      hits << Hit.new(x, y, box_w + 12.0, @style.row_h, Action.edit(setting.key)) if setting.edit
    end

    private def stepper(canvas : Canvas, hits : Array(Hit), setting : Setting, y : Float64) : Nil
      arrow_w = @style.arrow_w
      value_w = setting.kind.choice? ? choice_value_width(canvas, setting) : @style.value_w
      control_top = y + (@style.row_h - @style.control_h) / 2
      # 数値は記号で増減を表す。候補は並びを前後へ移るので、向きを表す記号にする。
      labels = setting.kind.stepper? ? @style.stepper_labels : @style.choice_labels
      start = @style.area.right - 12.0 - arrow_w * 2 - value_w
      previous_x, value_x, next_x = @widgets.stepper(
        canvas, start, control_top, @style.control_h, setting.value, arrow_w, value_w, labels)
      # 押せる範囲は行の高さいっぱいに取る。見た目より広いほうが、レーザーで外しにくい。
      hits << Hit.new(previous_x, y, arrow_w, @style.row_h, Action.set(setting.key, -1))
      hits << Hit.new(next_x, y, arrow_w, @style.row_h, Action.set(setting.key, 1))
      # 数値は、値を押すとキーボードで打てる。大きく動かすときに、ボタンを何度も押さずに済む。
      hits << Hit.new(value_x, y, value_w, @style.row_h, Action.edit(setting.key)) if setting.edit
    end

    # ボタンの行。幅は文言に合わせ、左へ寄せる。押せないボタンは色を落とし、押せる場所を作らない。
    #
    # 名前が "tab:" で始まるボタンは、設定を変えずにそのタブへ移る。
    private def button_row(canvas : Canvas, hits : Array(Hit), setting : Setting, y : Float64) : Nil
      button_w = (canvas.text_width(setting.label, body) + 40.0).clamp(160.0, width)
      @widgets.button(canvas, left, y, button_w, @style.row_h, setting.label, enabled: setting.on)
      return unless setting.on

      action = setting.key.starts_with?(Action::TAB_PREFIX) ? setting.key : Action.set(setting.key, 0)
      hits << Hit.new(left, y, button_w, @style.row_h, action)
    end
  end
end
