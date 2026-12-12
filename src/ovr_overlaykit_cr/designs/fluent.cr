require "../canvas"
require "../text"
require "../theme"
require "../widgets"
require "../icons/fluent"

module OvrOverlaykit
  # Fluent 2 の暗い配色に寄せた見た目。既定とは別のデザインシステムを当てる見本である。
  #
  # 既定の見た目（Theme.default と Widgets）は変えない。使うときは、アプリがこちらを選ぶ。
  #
  # ```
  # widgets = OvrOverlaykit::Fluent.widgets
  # canvas.clear(widgets.theme.roles.background)
  # widgets.button(canvas, 24.0, 96.0, 240.0, 42.0, "保存", primary: true)
  # page = OvrOverlaykit::SettingsPage.new(widgets)
  # ```
  #
  # 別のデザインシステムを当てるときは、この module と同じ 2 つを用意する。
  #
  # - 値（色、角の丸み、縁の太さ、余白）を入れた Theme。
  # - 形の違う部品だけを書き換えた Widgets の子クラス。
  #
  # 写したのは色、角の丸み、影、部品の形である。字の大きさと部品の高さは写していない。
  # Fluent の寸法はマウスと指に合わせてあり、レーザーで押すダッシュボードには小さい。
  # Theme#violations が空になる寸法（既定と同じ値）を使う。
  module Fluent
    # Fluent 2 の設計の値（microsoft/fluentui の tokens、暗い配色）から、使うものだけを写した。
    # 名前は、元の値の名前（colorNeutralBackground1 など）に合わせてある。
    module Tokens
      NEUTRAL_BACKGROUND_1        = Color.hex(0x292929)
      NEUTRAL_BACKGROUND_2        = Color.hex(0x1f1f1f)
      NEUTRAL_BACKGROUND_DISABLED = Color.hex(0x141414)
      NEUTRAL_FOREGROUND_1        = Color.hex(0xffffff)
      NEUTRAL_FOREGROUND_2        = Color.hex(0xd6d6d6)
      NEUTRAL_FOREGROUND_3        = Color.hex(0xadadad)
      NEUTRAL_FOREGROUND_DISABLED = Color.hex(0x5c5c5c)
      NEUTRAL_FOREGROUND_INVERTED = Color.hex(0x242424)
      NEUTRAL_FOREGROUND_ON_BRAND = Color.hex(0xffffff)
      NEUTRAL_STROKE_1            = Color.hex(0x666666)
      NEUTRAL_STROKE_2            = Color.hex(0x525252)
      NEUTRAL_STROKE_ACCESSIBLE   = Color.hex(0xadadad)
      NEUTRAL_STROKE_DISABLED     = Color.hex(0x424242)
      BRAND_BACKGROUND            = Color.hex(0x106ebe)
      COMPOUND_BRAND_BACKGROUND   = Color.hex(0x2899f5)
      STATUS_SUCCESS_FOREGROUND_1 = Color.hex(0x54b054)
      STATUS_WARNING_FOREGROUND_1 = Color.hex(0xfaa06b)
      STATUS_DANGER_FOREGROUND_1  = Color.hex(0xdc626d)
      STATUS_DANGER_BACKGROUND_3  = Color.hex(0xc50f1f)
      # 影の 2 つの層。周りへにじむ薄い影（ambient）と、下へ落ちる影（key）である。
      SHADOW_AMBIENT = Color.new(0.0, 0.0, 0.0, 0.24)
      SHADOW_KEY     = Color.new(0.0, 0.0, 0.0, 0.28)
      # 角の丸み（borderRadiusMedium、borderRadiusXLarge）。
      RADIUS_MEDIUM = 4.0
      RADIUS_XLARGE = 8.0
    end

    # Fluent に寄せたテーマ。字の大きさと部品の高さは、既定と同じである。
    def self.theme : Theme
      roles = Theme::Roles.new(
        background: Tokens::NEUTRAL_BACKGROUND_2,
        panel: Tokens::NEUTRAL_BACKGROUND_1,
        control: Tokens::NEUTRAL_BACKGROUND_1,
        line: Tokens::NEUTRAL_STROKE_2,
        text: Tokens::NEUTRAL_FOREGROUND_1,
        muted: Tokens::NEUTRAL_FOREGROUND_3,
        accent: Tokens::COMPOUND_BRAND_BACKGROUND,
        ok: Tokens::STATUS_SUCCESS_FOREGROUND_1,
        warn: Tokens::STATUS_WARNING_FOREGROUND_1,
        ng: Tokens::STATUS_DANGER_FOREGROUND_1,
        danger: Tokens::STATUS_DANGER_BACKGROUND_3,
        accent_ground: Tokens::BRAND_BACKGROUND,
        accent_text: Tokens::NEUTRAL_FOREGROUND_ON_BRAND)
      components = Theme::Components.new(
        panel_radius: Tokens::RADIUS_XLARGE,
        control_radius: Tokens::RADIUS_MEDIUM,
        control_border: 1.0,
        tab_radius: Tokens::RADIUS_MEDIUM,
        label_pad: 12.0,
        text_box_pad: 12.0)
      Theme.new(roles, Theme::Type.new, components)
    end

    # Fluent に寄せた部品。テーマを渡さなければ Fluent.theme を使う。
    def self.widgets(theme : Theme = Fluent.theme) : Widgets
      Widgets.new(theme)
    end

    # Fluent に寄せた部品の形。
    #
    # 既定の部品と違うのは次の点である。
    #
    # - 枠は、影を落として浮かせる。
    # - ボタンは細い縁で囲み、今押すべきボタンだけを塗る。
    # - 入と切は、つまみが左右へ動くスイッチで表す。文言は左に添える。
    # - 値を動かすボタンの記号は、字ではなくアイコンで描く。
    # - 選んでいるタブは、塗らずに下線で示す。
    # - 文字を打つ欄は、下の縁だけを明るくする。
    #
    # テーマの役割に無い色（縁、押せない部品、スイッチのつまみ）は Tokens から直に取る。
    # そのため、明るい配色へ替えるときは、テーマに加えてこのクラスの色も替える。
    class Widgets < ::OvrOverlaykit::Widgets
      # スイッチの高さが、部品の高さに占める割合。幅は高さの 2 倍にする。
      SWITCH_RATIO = 0.6
      # スイッチの縁からつまみまでの隙間が、スイッチの高さに占める割合。
      SWITCH_INSET = 0.18
      # スイッチと、左に添える文言の間。
      SWITCH_GAP = 8.0
      # 選んでいるタブの下線の太さ。
      TAB_INDICATOR = 3.0

      def initialize(theme : Theme = Fluent.theme)
        super(theme)
      end

      def panel(canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64) : Nil
        radius = @theme.components.panel_radius
        canvas.shadow_rect(x, y, width, height, Tokens::SHADOW_AMBIENT, radius: radius, blur: 2.0)
        canvas.shadow_rect(x, y, width, height, Tokens::SHADOW_KEY, radius: radius, blur: 4.0, dy: 2.0)
        canvas.fill_rect(x, y, width, height, @theme.roles.panel, radius: radius)
      end

      def button(
        canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String,
        enabled : Bool = true, primary : Bool = false, size : Float64 = @theme.type.body,
      ) : Nil
        roles = @theme.roles
        if !enabled
          disabled(canvas, x, y, width, height, label, size)
        elsif primary
          canvas.fill_rect(x, y, width, height, roles.filled_accent, radius: @theme.components.control_radius)
          label(canvas, x, y, width, height, label, size, roles.filled_accent_text, bold: true)
        else
          outlined(canvas, x, y, width, height, Tokens::NEUTRAL_STROKE_1)
          label(canvas, x, y, width, height, label, size, roles.text)
        end
      end

      def danger_button(
        canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String,
        armed : Bool = false, enabled : Bool = true,
        size : Float64 = @theme.type.body, armed_size : Float64 = @theme.type.small,
      ) : Nil
        roles = @theme.roles
        if !enabled
          disabled(canvas, x, y, width, height, label, size)
        elsif armed
          canvas.fill_rect(x, y, width, height, roles.danger, radius: @theme.components.control_radius)
          label(canvas, x, y, width, height, label, armed_size, Tokens::NEUTRAL_FOREGROUND_ON_BRAND, bold: true)
        else
          outlined(canvas, x, y, width, height, roles.ng)
          label(canvas, x, y, width, height, label, size, roles.text)
        end
      end

      def toggle(
        canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, on : Bool, label : String,
        size : Float64 = @theme.type.body,
      ) : Nil
        roles = @theme.roles
        track_h = Math.min(height * SWITCH_RATIO, width / 2)
        track_w = track_h * 2
        track_x = x + width - track_w
        track_y = y + (height - track_h) / 2
        if on
          canvas.fill_rect(track_x, track_y, track_w, track_h, roles.accent, radius: track_h / 2)
        else
          canvas.stroke_rect(track_x, track_y, track_w, track_h, Tokens::NEUTRAL_STROKE_ACCESSIBLE, radius: track_h / 2, line: @theme.components.control_border)
        end
        knob = track_h * (1.0 - SWITCH_INSET * 2)
        knob_x = on ? track_x + track_w - track_h * SWITCH_INSET - knob : track_x + track_h * SWITCH_INSET
        canvas.fill_rect(
          knob_x, track_y + track_h * SWITCH_INSET, knob, knob,
          on ? Tokens::NEUTRAL_FOREGROUND_INVERTED : Tokens::NEUTRAL_STROKE_ACCESSIBLE, radius: knob / 2)

        room = width - track_w - SWITCH_GAP
        return if label.empty? || room <= 0.0

        Text.draw_fitted(
          canvas, track_x - SWITCH_GAP, y + height / 2, label, size, on ? roles.text : roles.muted, room,
          align: Align::Right)
      end

      def arrow(
        canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String,
        enabled : Bool = true, size : Float64 = @theme.type.heading,
      ) : Nil
        outlined(canvas, x, y, width, height, enabled ? Tokens::NEUTRAL_STROKE_1 : Tokens::NEUTRAL_STROKE_DISABLED)
        symbol(canvas, x, y, width, height, label, size, enabled ? @theme.roles.text : Tokens::NEUTRAL_FOREGROUND_DISABLED)
      end

      # 設定画面が渡す記号の字を、アイコンへ読み替えて描く。知らない字は、字のまま描く。
      def symbol(
        canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String,
        size : Float64, color : Color,
      ) : Nil
        icon = SYMBOLS[label]?
        return super unless icon

        pad = @theme.components.arrow_pad
        side = {size, width - pad * 2, height - pad * 2}.min
        icon.draw_centered(canvas, x + width / 2, y + height / 2, side, color) if side > 0.0
      end

      # 記号の字と、代わりに描くアイコン。
      SYMBOLS = {
        "−" => FluentIcons::SUBTRACT_REGULAR,
        "-" => FluentIcons::SUBTRACT_REGULAR,
        "+" => FluentIcons::ADD_REGULAR,
        "<" => FluentIcons::CHEVRON_LEFT_REGULAR,
        "◀" => FluentIcons::CHEVRON_LEFT_REGULAR,
        ">" => FluentIcons::CHEVRON_RIGHT_REGULAR,
        "▶" => FluentIcons::CHEVRON_RIGHT_REGULAR,
        "▲" => FluentIcons::CHEVRON_UP_REGULAR,
        "▼" => FluentIcons::CHEVRON_DOWN_REGULAR,
      }

      def tab(
        canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String, selected : Bool,
        size : Float64 = @theme.type.body, padding : Float64 = @theme.components.label_pad,
      ) : Nil
        roles = @theme.roles
        Text.draw_fitted(
          canvas, x + width / 2, y + height / 2, label, size,
          selected ? roles.text : Tokens::NEUTRAL_FOREGROUND_2,
          Math.max(width - padding * 2, 0.0), bold: selected, align: Align::Center)
        return unless selected

        line_w = Math.max(width - padding * 2, 0.0)
        canvas.fill_rect(
          x + (width - line_w) / 2, y + height - TAB_INDICATOR, line_w, TAB_INDICATOR, roles.accent,
          radius: TAB_INDICATOR / 2)
      end

      def text_box(
        canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, value : String,
        enabled : Bool = true, size : Float64 = @theme.type.body,
      ) : Nil
        parts = @theme.components
        outlined(canvas, x, y, width, height, enabled ? Tokens::NEUTRAL_STROKE_1 : Tokens::NEUTRAL_STROKE_DISABLED)
        if enabled
          # 下の縁だけを明るくして、打てる欄だと分かるようにする。
          inset = parts.control_radius
          canvas.fill_rect(
            x + inset, y + height - parts.text_box_border, Math.max(width - inset * 2, 0.0), parts.text_box_border,
            Tokens::NEUTRAL_STROKE_ACCESSIBLE)
        end
        Text.draw_fitted(
          canvas, x + parts.text_box_pad, y + height / 2, value, size,
          enabled ? @theme.roles.text : Tokens::NEUTRAL_FOREGROUND_DISABLED,
          Math.max(width - parts.text_box_pad * 2, 0.0))
      end

      # 押せる部品の地を塗り、細い縁で囲む。
      private def outlined(canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, stroke : Color) : Nil
        parts = @theme.components
        canvas.fill_rect(x, y, width, height, @theme.roles.control, radius: parts.control_radius)
        canvas.stroke_rect(x, y, width, height, stroke, radius: parts.control_radius, line: parts.control_border)
      end

      # 押せないボタン。地、縁、字の色を落とす。
      private def disabled(
        canvas : Canvas, x : Float64, y : Float64, width : Float64, height : Float64, label : String, size : Float64,
      ) : Nil
        parts = @theme.components
        canvas.fill_rect(x, y, width, height, Tokens::NEUTRAL_BACKGROUND_DISABLED, radius: parts.control_radius)
        canvas.stroke_rect(x, y, width, height, Tokens::NEUTRAL_STROKE_DISABLED, radius: parts.control_radius, line: parts.control_border)
        label(canvas, x, y, width, height, label, size, Tokens::NEUTRAL_FOREGROUND_DISABLED)
      end
    end
  end
end
